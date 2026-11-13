#[test_only]
module futarchy_addr::v2_hardening_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::market;
    use futarchy_addr::vault;
    use futarchy_addr::config;
    use futarchy_addr::faucet;

    // --- Hardening Tests: Tiered Dispute Bonds ---

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_tiered_bond_small_market(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, _) = setup_hardening_test(aptos_framework, admin, user);
        
        // TVL = (Pass Yes + Pass No + Fail Yes + Fail No) = 4000 collateral.
        // 4000 < 5000 threshold -> Bond = 10% of 4000 = 400 USDC.
        let bond = autocrat::calculate_dispute_bond(proposal_addr);
        assert!(bond == 400 * 1000000, 101); 
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_tiered_bond_large_market(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, _) = setup_hardening_test(aptos_framework, admin, user);
        let pass_market = autocrat::get_pass_market_addr(proposal_addr);
        let fail_market = autocrat::get_fail_market_addr(proposal_addr);
        
        // User needs YES/NO tokens to add liquidity to the markets.
        vault::mint_pass_tokens(user, proposal_addr, 40000 * 1000000);
        vault::mint_fail_tokens(user, proposal_addr, 40000 * 1000000);

        // Add 20,000 Yes and 20,000 No to each.
        // total TVL adds 40k + 40k = 80k.
        // Initial TVL was 4k. Total ~84k.
        market::add_liquidity(user, pass_market, 20000 * 1000000, 20000 * 1000000);
        market::add_liquidity(user, fail_market, 20000 * 1000000, 20000 * 1000000);
        
        // 1% of 84,000 = 840.
        let bond = autocrat::calculate_dispute_bond(proposal_addr);
        assert!(bond == 840 * 1000000, 102);
    }

    // --- Hardening Tests: Dynamic Fees ---

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_fee_floor_enforcement(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, _) = setup_hardening_test(aptos_framework, admin, user);
        let pass_market = autocrat::get_pass_market_addr(proposal_addr);
        
        // User must mint NO tokens to swap for YES.
        vault::mint_pass_tokens(user, proposal_addr, 500 * 1000000); // Mints 500 Yes and 500 No
        
        // Swap 100 No for Yes.
        let amount_in = 100 * 1000000;
        market::swap(user, pass_market, true, amount_in, 0);
        
        assert!(market::get_cumulative_volume(pass_market) == (amount_in as u128), 103);
    }

    // --- Hardening Tests: Annulment Fees ---

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_annulment_fee_collection(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, collateral_meta) = setup_hardening_test(aptos_framework, admin, user);
        
        // 1. User must mint PASS tokens while vault is still open.
        vault::mint_pass_tokens(user, proposal_addr, 1000 * 1000000);

        // 2. Finalize as REJECTED (Outcome 2) -> PASS tokens are annulled.
        autocrat::set_status_for_test(proposal_addr, 5); // STATUS_REJECTED
        vault::resolve_vault_for_test(proposal_addr, 2); 
        
        let treasury = config::get_treasury_address();
        let treasury_before = primary_fungible_store::balance<Metadata>(treasury, collateral_meta);
        let user_before = primary_fungible_store::balance<Metadata>(signer::address_of(user), collateral_meta);
        
        vault::redeem_annulled_tokens(user, proposal_addr, 1000 * 1000000);
        
        let treasury_after = primary_fungible_store::balance<Metadata>(treasury, collateral_meta);
        let user_after = primary_fungible_store::balance<Metadata>(signer::address_of(user), collateral_meta);
        
        assert!(treasury_after == treasury_before + 5 * 1000000, 201);
        assert!(user_after == user_before + 995 * 1000000, 202);
    }

    // --- Helpers ---

    fun setup_hardening_test(aptos_framework: &signer, admin: &signer, user: &signer): (address, Object<Metadata>) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        timestamp::update_global_time_for_test_secs(1000);
        
        autocrat::test_init(admin);
        futarchy_addr::manager::init_test(admin);
        
        // Create USDC
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);
        
        // Fund user
        let collateral_mint = fungible_asset::generate_mint_ref(constructor_ref);
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, 1000000 * 1000000));
        
        // Submit proposal
        // This seeds user with 1000 Pass tokens and 1000 Fail tokens.
        autocrat::submit_proposal(
            user,
            string::utf8(b"Hardening Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_metadata,
            3600,
            1000 * 1000000,
            10000 * 1000000,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );

        let prop_addr = object::create_object_address(&signer::address_of(user), b"Hardening Test");
        (prop_addr, collateral_metadata)
    }
}
