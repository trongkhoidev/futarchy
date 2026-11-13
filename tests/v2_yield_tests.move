#[test_only]
module futarchy_addr::v2_yield_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::vault;
    use futarchy_addr::market;
    use futarchy_addr::config;
    use futarchy_addr::faucet;
    use futarchy_addr::math_utils as math;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_yield_accrual_and_redemption(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        
        // Create USDC
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);
        
        // Fund user
        let collateral_mint = fungible_asset::generate_mint_ref(constructor_ref);
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        
        // Submit proposal WITH yield bearing (is_yield_bearing = true, initial_rate = 1.0)
        let rate_scale = 1000000; // 10^6
        autocrat::submit_proposal(
            user,
            string::utf8(b"Yield Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_metadata,
            3600,
            1000 * 1000000,
            10000 * 1000000,
            std::vector::empty<u8>(),
            @0x1,
            true,
            (rate_scale as u128)
        );

        let proposal_addr = object::create_object_address(&signer::address_of(user), b"Yield Test");
        
        // 1. Accumulate yield: rate moves from 1.0 to 1.1 (10% growth)
        vault::update_exchange_rate(admin, proposal_addr, ((rate_scale * 11 / 10) as u128));
        
        // 2. Resolve market to PASS (Outcome 1) and metric to TRUE
        autocrat::set_status_for_test(proposal_addr, 8); // STATUS_FINALIZED
        vault::resolve_vault_for_test(proposal_addr, 1); // PASS
        vault::resolve_metric_for_test(proposal_addr, true); // Metric TRUE (YES tokens win)

        // 3. MUST remove liquidity first. User has 1000 LP tokens.
        let pass_market = autocrat::get_pass_market_addr(proposal_addr);
        market::remove_liquidity(user, pass_market, 1000 * 1000000);

        // 4. Redeem WINNING tokens (YES tokens from PASS set)
        let bal_before = primary_fungible_store::balance(signer::address_of(user), collateral_metadata);
        vault::redeem_winning_token(user, proposal_addr, 1000 * 1000000);
        let bal_after = primary_fungible_store::balance(signer::address_of(user), collateral_metadata);
        
        // Payout should be 1000 + 90 = 1090
        assert!(bal_after == bal_before + 1090 * 1000000, 101);
        
        // 5. Verify treasury got the 10 USDC performance fee
        let treasury = config::get_treasury_address();
        assert!(primary_fungible_store::balance(treasury, collateral_metadata) == 30 * 1000000, 102);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_yield_annulment_with_fee(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        let constructor_ref = &object::create_named_object(admin, b"USDC_ANNUL");
        faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);

        // Fund user (needed for listing fee and seeding)
        let collateral_mint = fungible_asset::generate_mint_ref(constructor_ref);
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        
        let rate_scale = 1000000;
        autocrat::submit_proposal(user, string::utf8(b"Annul Test"), string::utf8(b""), b"TICK", b"CAT", collateral_metadata, 3600, 1000 * 1000000, 10000 * 1000000, std::vector::empty<u8>(), @0x1, true, (rate_scale as u128));
        let proposal_addr = object::create_object_address(&signer::address_of(user), b"Annul Test");

        // 10% yield
        vault::update_exchange_rate(admin, proposal_addr, ((rate_scale * 11 / 10) as u128));

        // Resolve to REJECTED (Outcome 2) -> PASS tokens annulled.
        autocrat::set_status_for_test(proposal_addr, 5);
        vault::resolve_vault_for_test(proposal_addr, 2);

        // MUST remove liquidity from PASS market first. (Even if outcome is reject, PASS liquidity is locked in market object)
        let pass_market = autocrat::get_pass_market_addr(proposal_addr);
        market::remove_liquidity(user, pass_market, 1000 * 1000000);

        // Redeem annulled PASS tokens. 
        // Gross payout = 1000 principal + 90 yield = 1090.
        // Annulment fee (0.5%) on 1090 = 5.45 USDC.
        // Net payout = 1090 - 5.45 = 1084.55 USDC.
        let bal_before = primary_fungible_store::balance(signer::address_of(user), collateral_metadata);
        vault::redeem_annulled_tokens(user, proposal_addr, 1000 * 1000000);
        let bal_after = primary_fungible_store::balance(signer::address_of(user), collateral_metadata);
        
        assert!(bal_after == bal_before + 1084550000, 201); // 1084.55 USDC
    }

}
