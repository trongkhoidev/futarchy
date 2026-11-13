module futarchy_addr::autocrat {
    use std::signer;
    use std::string::{Self, String};
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::Metadata;
    use aptos_framework::primary_fungible_store;
    use aptos_framework::timestamp;
    use aptos_framework::event;
    
    
    friend futarchy_addr::oracle_adapter;

    struct ArbitratorVote has store, copy, drop {
        arbitrator: address,
        nullify: bool
    }

    #[event]
    struct ProposalCreatedEvent has drop, store {
        proposal_id: u64,
        proposal_address: address,
        creator: address,
        collateral_metadata: Object<Metadata>,
    }

    #[event]
    struct ProposalStatusChangedEvent has drop, store {
        proposal_id: u64,
        proposal_address: address,
        old_status: u8,
        new_status: u8,
    }

    #[event]
    struct VetoExercisedEvent has drop, store {
        proposal_id: u64,
        proposal_address: address,
        delegate: address,
    }

    /// Error codes
    const ERR_NOT_AUTHORIZED: u64 = 1;
    const ERR_PROPOSAL_NOT_FOUND: u64 = 2;
    const ERR_WINDOW_NOT_CLOSED: u64 = 104;
    const ERR_INVALID_STATUS: u64 = 105;
    const ERR_INSUFFICIENT_SIGNAL: u64 = 106;
    const ERR_WINDOW_TOO_SHORT: u64 = 107;
    const ERR_WINDOW_EXPIRED: u64 = 108;

    /// Proposal lifecycle status
    const STATUS_TRADING: u8 = 1;
    const STATUS_RESOLVED: u8 = 3;
    const STATUS_CANCELLED: u8 = 4;
    const STATUS_REJECTED: u8 = 5;
    const STATUS_PENDING_DISPUTE: u8 = 6;
    const STATUS_DISPUTED: u8 = 7;
    const STATUS_FINALIZED: u8 = 8;
    const STATUS_ABORTED: u8 = 9;

    struct Proposal has key {
        id: u64,
        creator: address,
        description: String,
        success_metric: String,
        collateral_metadata: Object<Metadata>,
        trading_window_start: u64,
        trading_window_end: u64,
        pass_market_addr: address,
        fail_market_addr: address,
        twap_pass: u128,
        twap_fail: u128,
        status: u8,
        resolution_timestamp: u64,
        winning_outcome: u8,
        execution_payload: vector<u8>,
        last_twap_update: u64,
        oracle_address: address,

        // V2 additions:
        dispute_window_end: u64,        // timestamp when challenge window closes
        dispute_bond_amount: u64,       // bond required to challenge
        disputer: address,              // address of the challenger
        dispute_status: u8,             // 0=None, 1=Challenged, 2=Upheld(Aborted), 3=Rejected
        proposed_metric_result: bool,   // the result proposed by the oracle
        dispute_filed_at: u64,          // timestamp when challenge was filed
        arbitration_votes: vector<ArbitratorVote>,
        execution_status: u8,           // 0=None, 1=Success, 2=Failed

        // Veto signal tracking (MetaDAO style aggregate)
        veto_signalers: vector<address>,
        veto_total_power: u128,
    }

    struct GlobalConfig has key {
        next_proposal_id: u64,
        min_signal_threshold: u128,
        min_trading_window_seconds: u64,
        pass_premium_bps: u64,
        treasury_address: address,

        // V2 additions:
        dispute_window_seconds: u64,
        arbitration_panel: vector<address>,
        arbitration_threshold: u64,
        veto_kill_threshold_bps: u64,
        listing_fee: u64,
    }

    fun init_module(admin: &signer) {
        move_to(admin, GlobalConfig {
            next_proposal_id: 1,
            min_signal_threshold: 1000,
            min_trading_window_seconds: 3600, // 1 hour minimum for tests/dev
            pass_premium_bps: 500, // 5% premium
            treasury_address: signer::address_of(admin),
            dispute_window_seconds: 86400, // 24 hours
            arbitration_panel: std::vector::singleton(signer::address_of(admin)),
            arbitration_threshold: 1,
            veto_kill_threshold_bps: 3333, // 33.33%
            listing_fee: 10 * 1000000, // 10 mUSDC default
        });
    }

    #[test_only]
    public fun test_init(admin: &signer) {
        init_module(admin);
    }

    public entry fun submit_proposal(
        account: &signer,
        description: String,
        success_metric: String,
        proposal_ticker: vector<u8>,
        proposal_category: vector<u8>,
        collateral_meta: Object<Metadata>,
        window_seconds: u64,
        initial_collateral: u64,
        liquidity_param: u128,
        execution_payload: vector<u8>,
        oracle_address: address,
        is_yield_bearing: bool,
        initial_exchange_rate: u128,
    ) acquires GlobalConfig {

        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let min_win = config.min_trading_window_seconds;
        assert!(window_seconds >= min_win, ERR_WINDOW_TOO_SHORT);
        validate_sigma(liquidity_param, (initial_collateral as u128));
        
        let creator_addr = signer::address_of(account);
        let config = borrow_global_mut<GlobalConfig>(@futarchy_addr);
        
        // Fee collection for non-admins (account that did not publish the module)
        if (creator_addr != @futarchy_addr) {
            let treasury = config.treasury_address;
            // Transfer listing fee (e.g., 10 USDC) to treasury
            primary_fungible_store::transfer(account, collateral_meta, treasury, config.listing_fee);
        };

        let proposal_id = config.next_proposal_id;
        config.next_proposal_id = proposal_id + 1;
        let start_time = timestamp::now_seconds();
        let end_time = start_time + window_seconds;

        let seed_bytes = *string::bytes(&copy description);
        let proposal_constructor_ref = &object::create_named_object(account, seed_bytes);
        let proposal_signer = &object::generate_signer(proposal_constructor_ref);
        let proposal_signer_addr = signer::address_of(proposal_signer);

        // Initialize Vault and get 4 token metadata objects
        let (p_yes, p_no, f_yes, f_no) = futarchy_addr::vault::initialize_vault(
            account,
            proposal_constructor_ref,
            proposal_id,
            collateral_meta,
            proposal_ticker,
            proposal_category,
            is_yield_bearing,
            initial_exchange_rate
        );


        // Initialize Markets and seed them
        // User now provides liquidity_param (sigma)
        let initial_x = (initial_collateral as u128); 
        let initial_y = (initial_collateral as u128);

        // Mint initial tokens to markets via vault
        futarchy_addr::vault::mint_pass_tokens(account, proposal_signer_addr, initial_collateral);
        futarchy_addr::vault::mint_fail_tokens(account, proposal_signer_addr, initial_collateral);

        let pass_seed = copy description;
        string::append(&mut pass_seed, string::utf8(b"_pass_market"));
        let pass_market_addr = futarchy_addr::market::create_pool(
            account, p_yes, p_no, liquidity_param, initial_x, initial_y, config.treasury_address, pass_seed
        );

        let fail_seed = description;
        string::append(&mut fail_seed, string::utf8(b"_fail_market"));
        let fail_market_addr = futarchy_addr::market::create_pool(
            account, f_yes, f_no, liquidity_param, initial_x, initial_y, config.treasury_address, fail_seed
        );

        // Seed pools with tokens minted above
        primary_fungible_store::transfer(account, p_yes, pass_market_addr, initial_collateral);
        primary_fungible_store::transfer(account, p_no, pass_market_addr, initial_collateral);
        primary_fungible_store::transfer(account, f_yes, fail_market_addr, initial_collateral);
        primary_fungible_store::transfer(account, f_no, fail_market_addr, initial_collateral);

        move_to(proposal_signer, Proposal {
            id: proposal_id,
            creator: creator_addr,
            description,
            success_metric,
            collateral_metadata: collateral_meta,
            trading_window_start: start_time,
            trading_window_end: end_time,
            pass_market_addr,
            fail_market_addr,
            twap_pass: 0,
            twap_fail: 0,
            status: STATUS_TRADING,
            resolution_timestamp: 0,
            winning_outcome: 0,
            execution_payload,
            last_twap_update: start_time,
            oracle_address,
            dispute_window_end: 0,
            dispute_bond_amount: 0,
            disputer: @0x0,
            dispute_status: 0,
            proposed_metric_result: false,
            dispute_filed_at: 0,
            arbitration_votes: std::vector::empty<ArbitratorVote>(),
            execution_status: 0,
            veto_signalers: std::vector::empty<address>(),
            veto_total_power: 0,
        });

        event::emit(ProposalCreatedEvent {
            proposal_id,
            proposal_address: proposal_signer_addr,
            creator: creator_addr,
            collateral_metadata: collateral_meta,
        });
    }

    public entry fun finalize_proposal(
        _account: &signer,
        proposal_address: address
    ) acquires Proposal, GlobalConfig {
        update_twap_internal(proposal_address);
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(timestamp::now_seconds() > proposal.trading_window_end, ERR_WINDOW_NOT_CLOSED);
        assert!(proposal.status == STATUS_TRADING, ERR_INVALID_STATUS);

        let pass_vol = futarchy_addr::market::get_cumulative_volume(proposal.pass_market_addr);
        let fail_vol = futarchy_addr::market::get_cumulative_volume(proposal.fail_market_addr);
        let total_vol = pass_vol + fail_vol;
        
        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let min_signal = config.min_signal_threshold;
        
        // Veto check: One can still call veto_proposal manually
        // if they have sufficient delegated power. Automatic kill
        // on total delegation is removed as it was logically flawed.


        let old_status = STATUS_TRADING;
        if (total_vol < min_signal) {
            proposal.status = STATUS_REJECTED;
            event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_REJECTED });
            return
        };

        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let premium_factor = 10000 + (config.pass_premium_bps as u128);
        if (proposal.twap_pass * 10000 > proposal.twap_fail * premium_factor) {
            proposal.status = STATUS_RESOLVED;
            proposal.winning_outcome = 1; 
            futarchy_addr::vault::resolve_enactment(proposal_address, 1);
            event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_RESOLVED });
        } else {
            proposal.status = STATUS_REJECTED;
            proposal.winning_outcome = 2;
            futarchy_addr::vault::resolve_enactment(proposal_address, 2);
            event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_REJECTED });
        };
    }

    public entry fun cancel_proposal(
        account: &signer,
        proposal_address: address
    ) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        let sender = signer::address_of(account);
        assert!(sender == proposal.creator || sender == @futarchy_addr, ERR_NOT_AUTHORIZED);
        assert!(proposal.status == STATUS_TRADING, ERR_INVALID_STATUS);

        let old_status = proposal.status;
        proposal.status = STATUS_CANCELLED;
        proposal.winning_outcome = 4; // Code for Cancelled
        futarchy_addr::vault::resolve_enactment(proposal_address, 4);
        event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_CANCELLED });
    }

    public entry fun signal_veto(
        account: &signer,
        proposal_address: address
    ) acquires Proposal, GlobalConfig {
        let delegate = signer::address_of(account);
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_TRADING || proposal.status == STATUS_RESOLVED || proposal.status == STATUS_PENDING_DISPUTE, ERR_INVALID_STATUS);

        let (already_signaled, _) = std::vector::index_of(&proposal.veto_signalers, &delegate);
        assert!(!already_signaled, ERR_NOT_AUTHORIZED);
        
        std::vector::push_back(&mut proposal.veto_signalers, delegate);
        let power = futarchy_addr::governance::get_veto_power(delegate);
        proposal.veto_total_power = proposal.veto_total_power + power;

        let total_supply = futarchy_addr::governance::get_total_supply();
        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        if (proposal.veto_total_power * 10000 >= total_supply * (config.veto_kill_threshold_bps as u128)) {
            let old_status = proposal.status;
            proposal.status = STATUS_CANCELLED;
            proposal.winning_outcome = 4;
            futarchy_addr::vault::resolve_enactment(proposal_address, 4);
            event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_CANCELLED });
            event::emit(VetoExercisedEvent { proposal_id: proposal.id, proposal_address, delegate });
        }
    }

    /// Calculates the required dispute bond based on tiered logic:
    /// - Max of 30% of total treasury (TVL) in the markets.
    /// - Hard cap of 500 USDC.
    /// Logic: min(30% of TVL, 500 USDC)
    public fun calculate_dispute_bond(proposal_address: address): u64 acquires Proposal {
        let proposal = borrow_global<Proposal>(proposal_address);
        let (pass_yes, pass_no) = futarchy_addr::market::get_reserves(proposal.pass_market_addr);
        let (fail_yes, fail_no) = futarchy_addr::market::get_reserves(proposal.fail_market_addr);
        let tvl = (pass_yes as u128) + (pass_no as u128) + (fail_yes as u128) + (fail_no as u128);
        
        let cap_30_pct = ((tvl * 30 / 100) as u64);
        let hard_cap_500 = 500 * 1000000;
        
        if (cap_30_pct < hard_cap_500) {
            cap_30_pct
        } else {
            hard_cap_500
        }
    }

    public entry fun update_twap(proposal_address: address) acquires Proposal {
        update_twap_internal(proposal_address);
    }

    fun update_twap_internal(proposal_address: address) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        if (proposal.status != STATUS_TRADING) return;
        let now = timestamp::now_seconds();
        if (now <= proposal.last_twap_update) return;
        let elapsed = (now - proposal.last_twap_update as u128);
        let (p_pass, _) = futarchy_addr::market::get_prices(proposal.pass_market_addr);
        let (p_fail, _) = futarchy_addr::market::get_prices(proposal.fail_market_addr);
        proposal.twap_pass = proposal.twap_pass + (p_pass * elapsed);
        proposal.twap_fail = proposal.twap_fail + (p_fail * elapsed);
        proposal.last_twap_update = now;
    }

    public(friend) fun set_pending_resolution(proposal_address: address, result: bool) acquires Proposal, GlobalConfig {
        let bond_amount = calculate_dispute_bond(proposal_address);
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_RESOLVED, ERR_INVALID_STATUS);
        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let window = config.dispute_window_seconds;
        let old_status = STATUS_RESOLVED;
        proposal.status = STATUS_PENDING_DISPUTE;
        proposal.dispute_window_end = timestamp::now_seconds() + window;
        proposal.dispute_bond_amount = bond_amount;
        proposal.proposed_metric_result = result;
        event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_PENDING_DISPUTE });
    }

    public fun finalize_resolution(_account: &signer, proposal_address: address) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_PENDING_DISPUTE, ERR_INVALID_STATUS);
        assert!(timestamp::now_seconds() > proposal.dispute_window_end, ERR_WINDOW_NOT_CLOSED);
        proposal.status = STATUS_FINALIZED;
        futarchy_addr::vault::resolve_metric(proposal_address, proposal.proposed_metric_result);
    }

    public(friend) fun challenge_resolution_internal(account: &signer, proposal_address: address) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_PENDING_DISPUTE, ERR_INVALID_STATUS);
        assert!(timestamp::now_seconds() <= proposal.dispute_window_end, ERR_WINDOW_EXPIRED);
        let bond_amount = proposal.dispute_bond_amount;
        let old_status = STATUS_PENDING_DISPUTE;
        futarchy_addr::vault::escrow_dispute_bond(account, proposal_address, bond_amount);
        proposal.status = STATUS_DISPUTED;
        proposal.disputer = signer::address_of(account);
        proposal.dispute_status = 1;
        proposal.dispute_filed_at = timestamp::now_seconds();
        event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_DISPUTED });
    }

    public entry fun arbitrate_dispute(account: &signer, proposal_address: address, nullify: bool) acquires Proposal, GlobalConfig {
        let arbitrator = signer::address_of(account);
        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let panel = config.arbitration_panel;
        let (is_arbitrator, _) = std::vector::index_of(&panel, &arbitrator);
        assert!(is_arbitrator, ERR_NOT_AUTHORIZED);
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_DISPUTED, ERR_INVALID_STATUS);
        let i = 0;
        let len = std::vector::length(&proposal.arbitration_votes);
        while (i < len) {
            assert!(std::vector::borrow(&proposal.arbitration_votes, i).arbitrator != arbitrator, ERR_NOT_AUTHORIZED);
            i = i + 1;
        };
        std::vector::push_back(&mut proposal.arbitration_votes, ArbitratorVote { arbitrator, nullify });
        let nullify_votes = 0;
        let dismiss_votes = 0;
        let i = 0;
        while (i < len + 1) {
            let vote = std::vector::borrow(&proposal.arbitration_votes, i);
            if (vote.nullify) { nullify_votes = nullify_votes + 1 } else { dismiss_votes = dismiss_votes + 1 };
            i = i + 1;
        };
        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let old_status = STATUS_DISPUTED;
        if (nullify_votes >= config.arbitration_threshold) { 
            proposal.status = STATUS_ABORTED;
            proposal.dispute_status = 2;
            futarchy_addr::vault::release_dispute_bond(proposal_address, proposal.disputer, proposal.dispute_bond_amount);
            futarchy_addr::vault::resolve_enactment(proposal_address, 4);
            event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_ABORTED });
        } else if (dismiss_votes >= config.arbitration_threshold) {
            proposal.status = STATUS_FINALIZED;
            proposal.dispute_status = 3;
            let treasury = config.treasury_address;
            futarchy_addr::vault::slash_dispute_bond(proposal_address, treasury, proposal.dispute_bond_amount);
            futarchy_addr::vault::resolve_metric(proposal_address, proposal.proposed_metric_result);
            event::emit(ProposalStatusChangedEvent { proposal_id: proposal.id, proposal_address, old_status, new_status: STATUS_FINALIZED });
        };
    }

    public entry fun execute_payload(_account: &signer, proposal_address: address) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_FINALIZED, ERR_INVALID_STATUS);
        assert!(proposal.winning_outcome == 1, ERR_INVALID_STATUS);
        assert!(proposal.execution_status == 0, ERR_INVALID_STATUS);
        
        let payload = &proposal.execution_payload;
        if (std::vector::length(payload) < 32) {
            proposal.execution_status = 2;
            return
        };

        let target_addr = futarchy_addr::math_utils::vector_to_address(std::vector::slice(payload, 0, 32));
        if (!futarchy_addr::manager::is_whitelisted(target_addr)) {
            proposal.execution_status = 2; // Failed due to whitelist
            return
        };

        futarchy_addr::executor::execute(payload);
        proposal.execution_status = 1;
    }

    public entry fun finalize_dispute_fallback(_account: &signer, proposal_address: address) acquires Proposal, GlobalConfig {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        assert!(proposal.status == STATUS_DISPUTED, ERR_INVALID_STATUS);
        assert!(timestamp::now_seconds() > proposal.dispute_filed_at + (72 * 3600), ERR_WINDOW_NOT_CLOSED);
        proposal.status = STATUS_FINALIZED;
        proposal.dispute_status = 3;
        let config = borrow_global<GlobalConfig>(@futarchy_addr);
        let treasury = config.treasury_address;
        futarchy_addr::vault::slash_dispute_bond(proposal_address, treasury, proposal.dispute_bond_amount);
        futarchy_addr::vault::resolve_metric(proposal_address, proposal.proposed_metric_result);
    }

    /// Validates the Gaussian liquidity parameter (Sigma).
    /// Sigma must be large enough to allow trading but small enough to maintain
    /// price sensitivity. A common range is 2x to 100x the initial reserve.
    fun validate_sigma(sigma: u128, initial_reserve: u128) {
        assert!(sigma >= initial_reserve, 201); // Too sensitive
        assert!(sigma <= initial_reserve * 1000, 202); // Too stiff
    }

    #[view]
    public fun get_proposal_trading_window(proposal_address: address): (u64, u64) acquires Proposal {
        let p = borrow_global<Proposal>(proposal_address);
        (p.trading_window_start, p.trading_window_end)
    }

    #[view]
    public fun get_governance_config_data(): (u64, u64, u64, u64) acquires GlobalConfig {
        let c = borrow_global<GlobalConfig>(@futarchy_addr);
        (c.pass_premium_bps, c.min_trading_window_seconds, (c.veto_kill_threshold_bps as u64), c.listing_fee)
    }

    #[view]
    public fun get_proposal_status(proposal_address: address): u8 acquires Proposal { borrow_global<Proposal>(proposal_address).status }
    #[view]
    public fun get_proposal_execution_status(proposal_address: address): u8 acquires Proposal { borrow_global<Proposal>(proposal_address).execution_status }
    #[view]
    public fun get_pass_market_addr(proposal_address: address): address acquires Proposal { borrow_global<Proposal>(proposal_address).pass_market_addr }
    #[view]
    public fun get_fail_market_addr(proposal_address: address): address acquires Proposal { borrow_global<Proposal>(proposal_address).fail_market_addr }
    #[view]
    public fun get_proposal_data(proposal_address: address): (u64, address, u8, u128, u128, u128) acquires Proposal {
        let p = borrow_global<Proposal>(proposal_address);
        (p.id, p.creator, p.status, p.twap_pass, p.twap_fail, p.veto_total_power)
    }
    #[view]
    public fun get_proposal_dispute_info(proposal_address: address): (u8, address, u64, bool) acquires Proposal {
        let p = borrow_global<Proposal>(proposal_address);
        (p.dispute_status, p.disputer, p.dispute_window_end, p.proposed_metric_result)
    }
    #[view]
    public fun get_pass_yes_meta(proposal_address: address): Object<Metadata> acquires Proposal {
        let p = borrow_global<Proposal>(proposal_address);
        futarchy_addr::market::get_yes_meta(p.pass_market_addr)
    }

    public entry fun update_global_config(
        admin: &signer,
        new_min_signal_threshold: u128,
        new_min_window: u64,
        new_pass_premium: u64,
        new_treasury_address: address
    ) acquires GlobalConfig {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_AUTHORIZED);
        let config = borrow_global_mut<GlobalConfig>(@futarchy_addr);
        config.min_signal_threshold = new_min_signal_threshold;
        config.min_trading_window_seconds = new_min_window;
        config.pass_premium_bps = new_pass_premium;
        config.treasury_address = new_treasury_address;
    }

    #[test_only]
    public fun set_status_for_test(proposal_address: address, status: u8) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        proposal.status = status;
    }
    #[test_only]
    public fun set_outcome_for_test(proposal_address: address, outcome: u8) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        proposal.winning_outcome = outcome;
    }
    #[test_only]
    public fun set_twap_for_test(proposal_address: address, pass: u128, fail: u128) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        proposal.twap_pass = pass;
        proposal.twap_fail = fail;
    }
    #[test_only]
    public fun set_payload_for_test(proposal_address: address, payload: vector<u8>) acquires Proposal {
        let proposal = borrow_global_mut<Proposal>(proposal_address);
        proposal.execution_payload = payload;
    }

    spec set_pending_resolution {
        pragma aborts_if_is_partial;
        let proposal = global<Proposal>(proposal_address);
        let now = timestamp::spec_now_seconds();
        let config = global<GlobalConfig>(@futarchy_addr);
        
        aborts_if !exists<Proposal>(proposal_address);
        aborts_if !exists<GlobalConfig>(@futarchy_addr);
        aborts_if proposal.status != STATUS_RESOLVED;
        
        ensures global<Proposal>(proposal_address).status == STATUS_PENDING_DISPUTE;
        ensures global<Proposal>(proposal_address).dispute_window_end == now + config.dispute_window_seconds;
        ensures global<Proposal>(proposal_address).proposed_metric_result == result;
    }

    spec finalize_resolution {
        pragma aborts_if_is_partial;
        let proposal = global<Proposal>(proposal_address);
        let now = timestamp::spec_now_seconds();
        
        aborts_if !exists<Proposal>(proposal_address);
        aborts_if proposal.status != STATUS_PENDING_DISPUTE;
        aborts_if now <= proposal.dispute_window_end;
        
        ensures global<Proposal>(proposal_address).status == STATUS_FINALIZED;
    }

    spec challenge_resolution_internal {
        pragma aborts_if_is_partial;
        let proposal = global<Proposal>(proposal_address);
        let now = timestamp::spec_now_seconds();
        
        aborts_if !exists<Proposal>(proposal_address);
        aborts_if proposal.status != STATUS_PENDING_DISPUTE;
        aborts_if now > proposal.dispute_window_end;
        
        ensures global<Proposal>(proposal_address).status == STATUS_DISPUTED;
        ensures global<Proposal>(proposal_address).disputer == signer::address_of(account);
        ensures global<Proposal>(proposal_address).dispute_status == 1;
    }

    spec arbitrate_dispute {
        pragma aborts_if_is_partial;
        let proposal = global<Proposal>(proposal_address);
        let config = global<GlobalConfig>(@futarchy_addr);
        let arbitrator = signer::address_of(account);

        aborts_if !exists<GlobalConfig>(@futarchy_addr);
        aborts_if !exists<Proposal>(proposal_address);
        aborts_if !exists_vector_element(config.arbitration_panel, arbitrator);
        aborts_if proposal.status != STATUS_DISPUTED;
        
        ensures len(global<Proposal>(proposal_address).arbitration_votes) == len(old(global<Proposal>(proposal_address).arbitration_votes)) + 1;
    }

    spec fun exists_vector_element<T>(v: vector<T>, e: T): bool {
        exists i in 0..len(v): v[i] == e
    }
    spec calculate_dispute_bond {
        pragma aborts_if_is_partial;
        let proposal = global<Proposal>(proposal_address);
        let pass_market = global<futarchy_addr::market::LiquidityPool>(proposal.pass_market_addr);
        let fail_market = global<futarchy_addr::market::LiquidityPool>(proposal.fail_market_addr);
        let tvl = pass_market.yes_reserve + pass_market.no_reserve + fail_market.yes_reserve + fail_market.no_reserve;
        
        // Large market case
        ensures tvl >= 5000 * 1000000 ==> (result >= 500 * 1000000);
        // Scaling case
        ensures tvl >= 5000 * 1000000 && (tvl / 100) > 500 * 1000000 ==> result == (tvl / 100);
    }
}

