module futarchy_addr::vault {
    use std::signer;
    use std::string::{Self, String};
    use aptos_std::string_utils;
    use std::option;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, MintRef, BurnRef};
    use aptos_framework::primary_fungible_store;
    use futarchy_addr::config;

    friend futarchy_addr::autocrat;
    #[test_only]
    friend futarchy_addr::vault_tests;


    /// Error codes
    const ERR_NOT_AUTHORIZED: u64 = 1;
    const ERR_VAULT_RESOLVED: u64 = 101;
    const ERR_VAULT_NOT_RESOLVED: u64 = 102;
    const ERR_INVALID_OUTCOME: u64 = 103;

    struct TokenSet has store {
        yes_metadata: Object<Metadata>,
        no_metadata: Object<Metadata>,
        mint_ref_yes: MintRef,
        burn_ref_yes: BurnRef,
        mint_ref_no: MintRef,
        burn_ref_no: BurnRef,
    }

    struct ConditionalVault has key {
        proposal_id: u64,
        collateral_metadata: Object<Metadata>,
        pass_tokens: TokenSet,
        fail_tokens: TokenSet,
        extend_ref: object::ExtendRef,
        total_collateral_locked: u64,
        resolved: bool,           // Enactment resolved
        winning_outcome: u8,     // 1=PASS, 2=FAIL
        metric_resolved: bool,    // Oracle resolved
        metric_result: bool,      // TRUE/FALSE

        // V2 additions: Yield-bearing collateral
        is_yield_bearing: bool,
        initial_exchange_rate: u128,  // Current exchange rate at vault creation
        accumulated_yield: u64,
        performance_fee_bps: u64,     // default: 1000 (10%)
    }


    /// Internal function to create YES/NO token metadata.
    public(friend) fun create_token_set(
        admin: &signer,
        collateral_metadata: Object<Metadata>,
        proposal_ticker: String,
        proposal_id: u64,
        branch_name: String,
        branch_symbol: String,
    ): TokenSet {
        // [Ticker] [ID] - [Branch] YES
        let yes_name = copy proposal_ticker;
        string::append(&mut yes_name, string::utf8(b" "));
        string::append(&mut yes_name, string_utils::to_string(&proposal_id));
        string::append(&mut yes_name, string::utf8(b" - "));
        string::append(&mut yes_name, copy branch_name);
        string::append(&mut yes_name, string::utf8(b" YES"));
        
        // [Ticker][ID][B]Y
        let yes_symbol = copy proposal_ticker;
        string::append(&mut yes_symbol, string_utils::to_string(&proposal_id));
        string::append(&mut yes_symbol, copy branch_symbol);
        string::append(&mut yes_symbol, string::utf8(b"Y"));
        
        let yes_seed = *string::bytes(&yes_name);
        // Truncate name for FA metadata to satisfy framework limits
        if (string::length(&yes_name) > 32) {
            yes_name = string::sub_string(&yes_name, 0, 32);
        };

        // Using a more robust seed to avoid collisions
        let yes_constructor_ref = &object::create_named_object(admin, yes_seed);
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            yes_constructor_ref,
            option::none(),
            yes_name,
            yes_symbol,
            fungible_asset::decimals(collateral_metadata),
            string::utf8(b""),
            string::utf8(b""),
        );

        let mint_ref_yes = fungible_asset::generate_mint_ref(yes_constructor_ref);
        let burn_ref_yes = fungible_asset::generate_burn_ref(yes_constructor_ref);
        let yes_metadata = object::object_from_constructor_ref<Metadata>(yes_constructor_ref);

        // [Ticker] [ID] - [Branch] NO
        let no_name = copy proposal_ticker;
        string::append(&mut no_name, string::utf8(b" "));
        string::append(&mut no_name, string_utils::to_string(&proposal_id));
        string::append(&mut no_name, string::utf8(b" - "));
        string::append(&mut no_name, copy branch_name);
        string::append(&mut no_name, string::utf8(b" NO"));
        
        // [Ticker][ID][B]N
        let no_symbol = copy proposal_ticker;
        string::append(&mut no_symbol, string_utils::to_string(&proposal_id));
        string::append(&mut no_symbol, copy branch_symbol);
        string::append(&mut no_symbol, string::utf8(b"N"));

        let no_seed = *string::bytes(&no_name);
        // Truncate name for FA metadata to satisfy framework limits
        if (string::length(&no_name) > 32) {
            no_name = string::sub_string(&no_name, 0, 32);
        };

        let no_constructor_ref = &object::create_named_object(admin, no_seed);
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            no_constructor_ref,
            option::none(),
            no_name,
            no_symbol,
            fungible_asset::decimals(collateral_metadata),
            string::utf8(b""),
            string::utf8(b""),
        );

        let mint_ref_no = fungible_asset::generate_mint_ref(no_constructor_ref);
        let burn_ref_no = fungible_asset::generate_burn_ref(no_constructor_ref);
        let no_metadata = object::object_from_constructor_ref<Metadata>(no_constructor_ref);

        TokenSet {
            yes_metadata,
            no_metadata,
            mint_ref_yes,
            burn_ref_yes,
            mint_ref_no,
            burn_ref_no,
        }
    }

    /// Mints PASS conditional tokens by depositing collateral.
    public entry fun mint_pass_tokens(
        account: &signer,
        proposal_address: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        assert!(!vault.resolved, ERR_VAULT_RESOLVED);

        let user_addr = signer::address_of(account);
        primary_fungible_store::transfer(account, vault.collateral_metadata, proposal_address, amount);
        vault.total_collateral_locked = vault.total_collateral_locked + amount;

        primary_fungible_store::deposit(user_addr, fungible_asset::mint(&vault.pass_tokens.mint_ref_yes, amount));
        primary_fungible_store::deposit(user_addr, fungible_asset::mint(&vault.pass_tokens.mint_ref_no, amount));
    }

    /// Mints FAIL conditional tokens by depositing collateral.
    public entry fun mint_fail_tokens(
        account: &signer,
        proposal_address: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        assert!(!vault.resolved, ERR_VAULT_RESOLVED);

        let user_addr = signer::address_of(account);
        primary_fungible_store::transfer(account, vault.collateral_metadata, proposal_address, amount);
        vault.total_collateral_locked = vault.total_collateral_locked + amount;

        primary_fungible_store::deposit(user_addr, fungible_asset::mint(&vault.fail_tokens.mint_ref_yes, amount));
        primary_fungible_store::deposit(user_addr, fungible_asset::mint(&vault.fail_tokens.mint_ref_no, amount));
    }

    /// Redeems annulled tokens (those whose enactment condition was NOT met).
    /// Both YES and NO must be provided together to get collateral back, 
    /// as their price is annulled to the same value.
    public entry fun redeem_annulled_tokens(
        account: &signer,
        proposal_address: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        assert!(vault.resolved, ERR_VAULT_NOT_RESOLVED);

        // If outcome is 4 (Cancelled), users can redeem either set using this function.
        // We add a new function for explicit cancellation but let's make this one flexible.
        // But for safety, we should have explicit functions.
        
        // If winning outcome was PASS (1), then FAIL tokens (2) are annulled.
        // If winning outcome was REJECTED/REJECTED (2/5), then PASS tokens (1) are annulled.
        let (burn_ref_yes, burn_ref_no, meta_yes, meta_no) = if (vault.winning_outcome == 1) {
            (&vault.fail_tokens.burn_ref_yes, &vault.fail_tokens.burn_ref_no, vault.fail_tokens.yes_metadata, vault.fail_tokens.no_metadata)
        } else {
            (&vault.pass_tokens.burn_ref_yes, &vault.pass_tokens.burn_ref_no, vault.pass_tokens.yes_metadata, vault.pass_tokens.no_metadata)
        };
        
        let user_addr = signer::address_of(account);
        fungible_asset::burn_from(burn_ref_yes, primary_fungible_store::ensure_primary_store_exists(user_addr, meta_yes), amount);
        fungible_asset::burn_from(burn_ref_no, primary_fungible_store::ensure_primary_store_exists(user_addr, meta_no), amount);

        let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
        
        let initial_payout = if (vault.is_yield_bearing && vault.total_collateral_locked > 0) {
            let yield_share = ( (amount as u128) * (vault.accumulated_yield as u128) / (vault.total_collateral_locked as u128) as u64 );
            amount + yield_share
        } else {
            amount
        };

        // Levy 0.5% (50 bps) annulment fee on the TOTAL amount (principal + yield)
        // Rounding UP to protect treasury and vault solvency: (amount * 50 + 9999) / 10000
        let fee_amount = ( ((initial_payout as u128) * 50 + 9999) / 10000 as u64 );
        let payout_amount = initial_payout - fee_amount;

        if (fee_amount > 0) {
            let treasury = config::get_treasury_address();
            primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, treasury, fee_amount);
        };

        primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, user_addr, payout_amount);
        vault.total_collateral_locked = vault.total_collateral_locked - amount;
    }


    /// Allows users to recover collateral from ANY set if the proposal was cancelled.
    public entry fun redeem_cancelled_tokens(
        account: &signer,
        proposal_address: address,
        amount: u64,
        is_pass_set: bool
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        assert!(vault.winning_outcome == 4, 108); // ERR_NOT_CANCELLED

        let (burn_ref_yes, burn_ref_no, meta_yes, meta_no) = if (is_pass_set) {
            (&vault.pass_tokens.burn_ref_yes, &vault.pass_tokens.burn_ref_no, vault.pass_tokens.yes_metadata, vault.pass_tokens.no_metadata)
        } else {
            (&vault.fail_tokens.burn_ref_yes, &vault.fail_tokens.burn_ref_no, vault.fail_tokens.yes_metadata, vault.fail_tokens.no_metadata)
        };
        
        let user_addr = signer::address_of(account);
        fungible_asset::burn_from(burn_ref_yes, primary_fungible_store::ensure_primary_store_exists(user_addr, meta_yes), amount);
        fungible_asset::burn_from(burn_ref_no, primary_fungible_store::ensure_primary_store_exists(user_addr, meta_no), amount);

        let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
        
        let payout_amount = amount;
        primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, user_addr, payout_amount);
        vault.total_collateral_locked = vault.total_collateral_locked - payout_amount;
    }

    /// Redeems the actually winning token (the one matching enactment AND oracle).
    public entry fun redeem_winning_token(
        account: &signer,
        proposal_address: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        assert!(vault.metric_resolved, ERR_VAULT_NOT_RESOLVED);

        // Determine which specific token in the winning set is the winner
        let burn_ref = if (vault.winning_outcome == 1) { // PASS set won enactment
            if (vault.metric_result) { &vault.pass_tokens.burn_ref_yes } else { &vault.pass_tokens.burn_ref_no }
        } else { // FAIL set won enactment
            if (vault.metric_result) { &vault.fail_tokens.burn_ref_yes } else { &vault.fail_tokens.burn_ref_no }
        };
        
        let meta = if (vault.winning_outcome == 1) {
            if (vault.metric_result) { vault.pass_tokens.yes_metadata } else { vault.pass_tokens.no_metadata }
        } else {
            if (vault.metric_result) { vault.fail_tokens.yes_metadata } else { vault.fail_tokens.no_metadata }
        };
        
        let user_addr = signer::address_of(account);
        fungible_asset::burn_from(burn_ref, primary_fungible_store::ensure_primary_store_exists(user_addr, meta), amount);

        let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
        
        // Calculate payout including yield
        let payout_amount = if (vault.is_yield_bearing && vault.total_collateral_locked > 0) {
            let yield_share = ( (amount as u128) * (vault.accumulated_yield as u128) / (vault.total_collateral_locked as u128) as u64 );
            amount + yield_share
        } else {
            amount
        };

        primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, user_addr, payout_amount);
        vault.total_collateral_locked = vault.total_collateral_locked - amount;
    }


    public entry fun redeem_both_tokens(
        account: &signer,
        proposal_address: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        assert!(!vault.resolved, ERR_VAULT_RESOLVED);

        let user_addr = signer::address_of(account);
        
        // Burn PASS tokens
        fungible_asset::burn_from(&vault.pass_tokens.burn_ref_yes, primary_fungible_store::ensure_primary_store_exists(user_addr, vault.pass_tokens.yes_metadata), amount);
        fungible_asset::burn_from(&vault.pass_tokens.burn_ref_no, primary_fungible_store::ensure_primary_store_exists(user_addr, vault.pass_tokens.no_metadata), amount);
        
        // Burn FAIL tokens
        fungible_asset::burn_from(&vault.fail_tokens.burn_ref_yes, primary_fungible_store::ensure_primary_store_exists(user_addr, vault.fail_tokens.yes_metadata), amount);
        fungible_asset::burn_from(&vault.fail_tokens.burn_ref_no, primary_fungible_store::ensure_primary_store_exists(user_addr, vault.fail_tokens.no_metadata), amount);

        let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
        
        let payout_amount = 2 * amount;
        primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, user_addr, payout_amount);
        vault.total_collateral_locked = vault.total_collateral_locked - payout_amount;
    }

    #[test_only]
    public fun resolve_vault_for_test(proposal_address: address, outcome: u8) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        vault.resolved = true;
        vault.winning_outcome = outcome;
    }

    #[test_only]
    public fun resolve_metric_for_test(proposal_address: address, result: bool) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        vault.metric_resolved = true;
        vault.metric_result = result;
    }

    public(friend) fun resolve_enactment(proposal_address: address, outcome: u8) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        vault.resolved = true;
        vault.winning_outcome = outcome;
    }

    public(friend) fun resolve_metric(proposal_address: address, result: bool) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        vault.metric_resolved = true;
        vault.metric_result = result;
    }

    /// Escrows a dispute bond from a challenger.
    public(friend) fun escrow_dispute_bond(
        account: &signer,
        proposal_address: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        primary_fungible_store::transfer(account, vault.collateral_metadata, proposal_address, amount);
        vault.total_collateral_locked = vault.total_collateral_locked + amount;
    }

    /// Releases the dispute bond back to the challenger.
    public(friend) fun release_dispute_bond(
        proposal_address: address,
        challenger: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
        primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, challenger, amount);
        vault.total_collateral_locked = vault.total_collateral_locked - amount;
    }

    /// Slashes the dispute bond to the treasury.
    public(friend) fun slash_dispute_bond(
        proposal_address: address,
        treasury: address,
        amount: u64
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
        primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, treasury, amount);
        vault.total_collateral_locked = vault.total_collateral_locked - amount;
    }

    public(friend) fun initialize_vault(
        admin: &signer,
        proposal_constructor_ref: &object::ConstructorRef,
        proposal_id: u64,
        collateral_metadata: Object<Metadata>,
        proposal_ticker: vector<u8>,
        proposal_category: vector<u8>, // unused here currently
        is_yield_bearing: bool,
        initial_exchange_rate: u128,
    ): (Object<Metadata>, Object<Metadata>, Object<Metadata>, Object<Metadata>) {
        let proposal_signer = &object::generate_signer(proposal_constructor_ref);
        let extend_ref = object::generate_extend_ref(proposal_constructor_ref);
        
        let ticker_str = string::utf8(proposal_ticker);

        let pass_tokens = create_token_set(admin, collateral_metadata, copy ticker_str, proposal_id, string::utf8(b"Pass"), string::utf8(b"P"));
        let fail_tokens = create_token_set(admin, collateral_metadata, copy ticker_str, proposal_id, string::utf8(b"Fail"), string::utf8(b"F"));

        let res_pass_yes = pass_tokens.yes_metadata;
        let res_pass_no = pass_tokens.no_metadata;
        let res_fail_yes = fail_tokens.yes_metadata;
        let res_fail_no = fail_tokens.no_metadata;

        move_to(proposal_signer, ConditionalVault {
            proposal_id,
            collateral_metadata,
            pass_tokens,
            fail_tokens,
            extend_ref,
            total_collateral_locked: 0,
            resolved: false,
            winning_outcome: 0,
            metric_resolved: false,
            metric_result: false,
            is_yield_bearing,
            initial_exchange_rate,
            accumulated_yield: 0,
            performance_fee_bps: 1000, // 10% default
        });
        
        (res_pass_yes, res_pass_no, res_fail_yes, res_fail_no)
    }

    /// Admin can update yield parameters (e.g. performance fee)
    public entry fun set_yield_parameters(
        admin: &signer,
        proposal_address: address,
        new_performance_fee_bps: u64
    ) acquires ConditionalVault {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_AUTHORIZED);
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        vault.performance_fee_bps = new_performance_fee_bps;
    }

    /// Update the current exchange rate and calculate accumulated yield.
    public entry fun update_exchange_rate(
        _account: &signer,
        proposal_address: address,
        current_exchange_rate: u128
    ) acquires ConditionalVault {
        let vault = borrow_global_mut<ConditionalVault>(proposal_address);
        if (!vault.is_yield_bearing) return;
        
        // If current rate is higher than initial, there is yield
        if (current_exchange_rate > vault.initial_exchange_rate) {
            let yield_per_token = current_exchange_rate - vault.initial_exchange_rate;
            // Total yield = yield_per_token * total_locked / initial_exchange_rate
            // Scaling might be tricky here. let's assume rates are 10^12 scale.
            let total_yield = ( (vault.total_collateral_locked as u128) * yield_per_token / vault.initial_exchange_rate as u64 );
            
            // Deduct performance fee (e.g. 10%)
            let performance_fee = ( (total_yield as u128) * (vault.performance_fee_bps as u128) / 10000 as u64 );
            let net_yield = total_yield - performance_fee;
            
            vault.accumulated_yield = vault.accumulated_yield + net_yield;
            
            // Collect performance fee to treasury
            if (performance_fee > 0) {
                let treasury = config::get_treasury_address();
                let vault_signer = object::generate_signer_for_extending(&vault.extend_ref);
                primary_fungible_store::transfer(&vault_signer, vault.collateral_metadata, treasury, performance_fee);
            };
        };
    }




    spec escrow_dispute_bond {
        pragma aborts_if_is_partial;
        let vault = global<ConditionalVault>(proposal_address);
        aborts_if !exists<ConditionalVault>(proposal_address);
        ensures global<ConditionalVault>(proposal_address).total_collateral_locked == vault.total_collateral_locked + amount;
    }

    spec release_dispute_bond {
        pragma aborts_if_is_partial;
        let vault = global<ConditionalVault>(proposal_address);
        aborts_if !exists<ConditionalVault>(proposal_address);
        ensures global<ConditionalVault>(proposal_address).total_collateral_locked == vault.total_collateral_locked - amount;
    }

    spec slash_dispute_bond {
        pragma aborts_if_is_partial;
        let vault = global<ConditionalVault>(proposal_address);
        aborts_if !exists<ConditionalVault>(proposal_address);
        ensures global<ConditionalVault>(proposal_address).total_collateral_locked == vault.total_collateral_locked - amount;
    }

    spec redeem_winning_token {
        pragma aborts_if_is_partial;
        let vault = global<ConditionalVault>(proposal_address);
        
        aborts_if !exists<ConditionalVault>(proposal_address);
        aborts_if !vault.metric_resolved;
        aborts_if vault.total_collateral_locked < amount;
        
        ensures global<ConditionalVault>(proposal_address).total_collateral_locked == vault.total_collateral_locked - amount;
    }

    spec update_exchange_rate {
        pragma aborts_if_is_partial;
        let vault = global<ConditionalVault>(proposal_address);
        
        aborts_if !exists<ConditionalVault>(proposal_address);
        
        // If yield is earned, accumulated_yield increases or remains same
        ensures vault.is_yield_bearing && current_exchange_rate > vault.initial_exchange_rate ==> 
            global<ConditionalVault>(proposal_address).accumulated_yield >= vault.accumulated_yield;
    }


    #[test_only]
    public fun get_pass_no_meta_for_test(proposal_address: address): Object<Metadata> acquires ConditionalVault {
        borrow_global<ConditionalVault>(proposal_address).pass_tokens.no_metadata
    }
    #[test_only]
    public fun get_fail_no_meta_for_test(proposal_address: address): Object<Metadata> acquires ConditionalVault {
        borrow_global<ConditionalVault>(proposal_address).fail_tokens.no_metadata
    }
}
