#[test_only]
module futarchy_addr::integration_tests {
    use std::signer;
    use std::string;
    use std::option;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    use aptos_framework::timestamp;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::vault;
    use futarchy_addr::market;
    use futarchy_addr::oracle_adapter;
    use futarchy_addr::faucet;
    use futarchy_addr::math_utils as math;
    use switchboard_adapter::aggregator;
    use switchboard_adapter::decimal;
    use futarchy_addr::config;

    fun setup_test(aptos_framework: &signer, admin: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        faucet::init_faucet(admin);
        let collateral_meta = faucet::get_collateral_metadata();
        config::test_init(admin, collateral_meta);
        autocrat::test_init(admin);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_full_lifecycle(aptos_framework: &signer, admin: &signer, user: &signer) {
        // 1. Setup
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));

        // 2. Create Collateral Token (USDC)
        let collateral_ref = &object::create_named_object(admin, b"USDC");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            collateral_ref,
            option::none(),
            string::utf8(b"USDC"),
            string::utf8(b"USDC"),
            6,
            string::utf8(b""),
            string::utf8(b""),
        );
        let collateral_meta = object::object_from_constructor_ref<Metadata>(collateral_ref);
        let collateral_mint = fungible_asset::generate_mint_ref(collateral_ref);
        
        let scale = math::get_scale();
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, (10000 * scale as u64)));

        // 3. Submit Proposal
        let prop_desc = string::utf8(b"Prop 1");
        autocrat::submit_proposal(
            user,
            prop_desc,
            string::utf8(b"Increase users by 10%"),
            collateral_meta,
            3600, // 1 hour window
            (1000 * scale as u64), // initial collateral
            (10000 * scale as u128), // Sigma
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Prop 1");
        let pass_market_addr = autocrat::get_pass_market_addr(prop_addr);
        
        let lp_meta = market::get_lp_metadata(pass_market_addr);
        assert!(primary_fungible_store::balance(signer::address_of(user), lp_meta) == (1000 * scale as u64), 10);
        
        // 4. Trade on Pass Market
        // (already have pass_market_addr)
        
        // Mint more conditional tokens for trading
        vault::mint_pass_tokens(user, prop_addr, (1000 * scale as u64));
        vault::mint_fail_tokens(user, prop_addr, (1000 * scale as u64));
        
        // Buy YES with NO on Pass Market
        market::swap(user, pass_market_addr, true, (500 * scale as u64), 0);
        
        // Price of YES should have increased
        let (p_yes, _) = market::get_prices(pass_market_addr);
        assert!(p_yes > 500000000000, 1);
        
        // Update TWAP
        autocrat::update_twap(prop_addr);

        // Update TWAP multiple times to ensure it accumulates
        let i = 0;
        while (i < 5) {
            autocrat::update_twap(prop_addr);
            timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 10);
            i = i + 1;
        };

        // 5. Advance Time
        timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 4000);
        
        // 6. Finalize Proposal
        autocrat::finalize_proposal(admin, prop_addr);
        
        // 7. Resolve Metric using Oracle Adapter
        let aggregator_addr = aggregator::new_aggregator(
            admin,
            @0x1,
            string::utf8(b"Metrc"),
            std::vector::empty<u8>(),
            1,
            1000,
            1000,
            1
        );
        let aggregator_obj = object::address_to_object<aggregator::Aggregator>(aggregator_addr);
        aggregator::set_current_result(aggregator_obj, decimal::new(1, false), timestamp::now_seconds());

        oracle_adapter::resolve_with_switchboard(
            admin,
            prop_addr,
            aggregator_addr,
            std::vector::empty<vector<u8>>(),
            1000
        );

        // Fast forward 24h
        timestamp::fast_forward_seconds(86401);
        oracle_adapter::finalize_after_window(admin, prop_addr);

        assert!(autocrat::get_proposal_status(prop_addr) == 8, 10);
        
        // 8. Redeem Winning Token (PASS-YES)
        let user_addr = signer::address_of(user);
        let balance_before = primary_fungible_store::balance(user_addr, collateral_meta);
        
        // User has some PASS-YES from swap and from mint
        vault::redeem_winning_token(user, prop_addr, (100 * scale as u64));
        
        let balance_after = primary_fungible_store::balance(user_addr, collateral_meta);
        assert!(balance_after > balance_before, 2);
        
        // 9. Redeem Annulled Tokens (FAIL set)
        // User has FAIL tokens from minting (roughly 1000 of each left)
        vault::redeem_annulled_tokens(user, prop_addr, (500 * scale as u64));
        assert!(primary_fungible_store::balance(user_addr, collateral_meta) > balance_after, 3);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, whale = @0x456)]
    fun test_whale_manipulation(aptos_framework: &signer, admin: &signer, user: &signer, whale: &signer) {
        // 1. Setup
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        account::create_account_for_test(signer::address_of(whale));

        // 2. Create Collateral
        let collateral_ref = &object::create_named_object(admin, b"USDC");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            collateral_ref,
            option::none(),
            string::utf8(b"USDC"),
            string::utf8(b"USDC"),
            6,
            string::utf8(b""),
            string::utf8(b""),
        );
        let collateral_meta = object::object_from_constructor_ref<Metadata>(collateral_ref);
        let collateral_mint = fungible_asset::generate_mint_ref(collateral_ref);
        
        let scale = math::get_scale();
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, (1000 * scale as u64)));
        primary_fungible_store::deposit(signer::address_of(whale), fungible_asset::mint(&collateral_mint, (10000000 * scale as u64)));

        // 3. Submit Proposal
        autocrat::submit_proposal(
            user,
            string::utf8(b"Whale Test"),
            string::utf8(b"Manipulate me"),
            collateral_meta,
            3600, // 1 hour window
            (100 * scale as u64),
            (1000 * scale as u128), // Sigma
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Whale Test");
        let pass_market_addr = autocrat::get_pass_market_addr(prop_addr);
        let fail_market_addr = autocrat::get_fail_market_addr(prop_addr);

        // 4. Normal Trading (User bets PASS > FAIL)
        vault::mint_pass_tokens(user, prop_addr, (100 * scale as u64));
        market::swap(user, pass_market_addr, true, (50 * scale as u64), 0); // Price of PASS-YES increases
        
        // 5. Normal period (3000 seconds)
        timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 3000);
        autocrat::update_twap(prop_addr); // Snapshot the good price for a long duration

        // 6. Whale Attack (at the very end)
        timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 500); // 3500/3600 total
        
        vault::mint_fail_tokens(whale, prop_addr, (1000 * scale as u64));
        market::swap(whale, fail_market_addr, true, (800 * scale as u64), 0); // Price spike on FAIL
        
        // At this point p_fail > p_pass
        let (p_pass, _) = market::get_prices(pass_market_addr);
        let (p_fail, _) = market::get_prices(fail_market_addr);
        assert!(p_fail > p_pass, 4);

        // 7. Finalize immediately (only 200 seconds of whale price)
        timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 200);
        autocrat::finalize_proposal(admin, prop_addr);
        
        // 8. Verify status is still PASS (RESOLVED) because TWAP defended it
        // The 3000s of PASS favor > 10s of FAIL favor
        assert!(autocrat::get_proposal_status(prop_addr) == 3, 5); // 3 = STATUS_RESOLVED (Pass)
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr)]
    fun test_initial_markets_seeding(aptos_framework: &signer, admin: &signer) {
        // 1. Setup
        setup_test(aptos_framework, admin);
        
        // 2. Initialize Faucet (Already handled in setup_test)
        faucet::update_faucet_config(admin, 1000 * 1000000, 0, 10000 * 1000000, false);
        faucet::claim(admin);
        faucet::claim(admin); // Get 2000 total
        faucet::claim(admin); // Buffer
        
        let collateral_meta = faucet::get_collateral_metadata();
        let initial_liquidity = 500 * 1000000;
        let window_seconds = 604800; // 1 week
        
        // 3. Seed Sports Market
        autocrat::submit_proposal(
            admin,
            string::utf8(b"NBA: Lakers vs Celtics"),
            string::utf8(b"API-Sports"),
            collateral_meta,
            window_seconds,
            initial_liquidity,
            (initial_liquidity as u128) * 10,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        
        // 4. Seed News Market
        autocrat::submit_proposal(
            admin,
            string::utf8(b"Switchboard V3 Launch"),
            string::utf8(b"GNews"),
            collateral_meta,
            window_seconds,
            initial_liquidity,
            (initial_liquidity as u128) * 10,
            std::vector::empty<u8>(),
            @0x2,
            false,
            0
        );
        
        // 5. Verify Markets exist
        let sports_prop_addr = object::create_object_address(&signer::address_of(admin), b"NBA: Lakers vs Celtics");
        let news_prop_addr = object::create_object_address(&signer::address_of(admin), b"Switchboard V3 Launch");
        
        assert!(autocrat::get_proposal_status(sports_prop_addr) == 1, 10);
        assert!(autocrat::get_proposal_status(news_prop_addr) == 1, 11);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_market_accuracy_convergence(aptos_framework: &signer, admin: &signer, user: &signer) {
        // 1. Setup
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        
        let initial_liquidity = 1000 * 1000000;
        let collateral_ref = &object::create_named_object(admin, b"AccuracyUSDC");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(collateral_ref, option::none(), string::utf8(b"USDC"), string::utf8(b"USDC"), 6, string::utf8(b""), string::utf8(b""));
        let collateral_meta = object::object_from_constructor_ref<Metadata>(collateral_ref);
        let collateral_mint = fungible_asset::generate_mint_ref(collateral_ref);
        primary_fungible_store::deposit(signer::address_of(admin), fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, 10000 * 1000000));

        // 2. Create Market (Implied Prob 50%)
        autocrat::submit_proposal(admin, string::utf8(b"Test"), string::utf8(b""), collateral_meta, 3600, initial_liquidity, (initial_liquidity as u128) * 10, std::vector::empty<u8>(), @0x1, false, 0);
        let prop_addr = object::create_object_address(&signer::address_of(admin), b"Test");
        let pass_market_addr = autocrat::get_pass_market_addr(prop_addr);

        // 3. Initial Price Check (should be 0.5)
        let (p_yes, p_no) = market::get_prices(pass_market_addr);
        assert!(p_yes == 500000000000, 20); // 0.5 * 10^12

        // 4. Large Buy YES (should increase p_yes significantly)
        vault::mint_pass_tokens(user, prop_addr, 500 * 1000000);
        market::swap(user, pass_market_addr, true, 400 * 1000000, 0);
        
        let (p1, _) = market::get_prices(pass_market_addr);
        assert!(p1 > p_yes, 21);
        
        // 5. Large Buy NO (should decrease p_yes)
        vault::mint_pass_tokens(user, prop_addr, 600 * 1000000);
        market::swap(user, pass_market_addr, false, 500 * 1000000, 0);
        
        let (p2, _) = market::get_prices(pass_market_addr);
        assert!(p2 < p1, 22);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_sigma_sensitivity(aptos_framework: &signer, admin: &signer, user: &signer) {
        // 1. Setup
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        
        let initial_liquidity = 1000 * 1000000;
        let collateral_ref = &object::create_named_object(admin, b"SigmaUSDC");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(collateral_ref, option::none(), string::utf8(b"USDC"), string::utf8(b"USDC"), 6, string::utf8(b""), string::utf8(b""));
        let collateral_meta = object::object_from_constructor_ref<Metadata>(collateral_ref);
        let collateral_mint = fungible_asset::generate_mint_ref(collateral_ref);
        primary_fungible_store::deposit(signer::address_of(admin), fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, 10000 * 1000000));

        // 2. Create Market with σ = 10000 * 10^6 (consistent with reserve decimals)
        autocrat::submit_proposal(admin, string::utf8(b"SigmaTest"), string::utf8(b""), collateral_meta, 3600, initial_liquidity, 10000 * 1000000, std::vector::empty<u8>(), @0x1, false, 0);
        let prop_addr = object::create_object_address(&signer::address_of(admin), b"SigmaTest");
        let pass_market_addr = autocrat::get_pass_market_addr(prop_addr);

        // 3. Trade with σ = 10000 (standard sensitivity)
        vault::mint_pass_tokens(user, prop_addr, 500 * 1000000);
        let (p_start, _) = market::get_prices(pass_market_addr);
        market::swap(user, pass_market_addr, true, 200 * 1000000, 0);
        let (p_low_sigma, _) = market::get_prices(pass_market_addr);
        let impact_low = p_low_sigma - p_start;

        // 4. Increase σ to 20000 (deepen liquidity)
        market::update_liquidity_parameter(admin, pass_market_addr, 20000 * math::get_scale());
        
        // 5. Build up a fresh pool state or just trade again to see impact
        // For simplicity, we compare the same trade size impact
        vault::mint_pass_tokens(user, prop_addr, 500 * 1000000);
        let (p_start2, _) = market::get_prices(pass_market_addr);
        market::swap(user, pass_market_addr, true, 200 * 1000000, 0);
        let (p_high_sigma, _) = market::get_prices(pass_market_addr);
        let impact_high = p_high_sigma - p_start2;

        // 6. Impact with high sigma should be significantly lower than with low sigma
        assert!(impact_high < impact_low, 30);
    }

    #[test(admin = @futarchy_addr, user = @0x123, aptos_framework = @0x1)]
    public fun test_proposal_cancellation(
        admin: &signer,
        user: &signer,
        aptos_framework: &signer
    ) {
        // 1. Setup
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        let scale = 1000000;
        faucet::claim(user);
        
        let collateral_meta = faucet::get_collateral_metadata();
        
        // 2. Submit Proposal
        autocrat::submit_proposal(
            user,
            string::utf8(b"Cancel Test"),
            string::utf8(b"Metric"),
            collateral_meta,
            3600,
            100 * scale,
            1000 * (scale as u128),
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Cancel Test");
        
        // 3. User mints more tokens
        vault::mint_pass_tokens(user, prop_addr, 50 * scale);
        
        // 4. Cancel Proposal
        autocrat::cancel_proposal(user, prop_addr);
        assert!(autocrat::get_proposal_status(prop_addr) == 4, 1);
        
        // 5. User MUST remove liquidity first to get their conditional tokens back from the markets
        let pass_market = autocrat::get_pass_market_addr(prop_addr);
        let fail_market = autocrat::get_fail_market_addr(prop_addr);
        let lp_meta_pass = market::get_lp_metadata(pass_market);
        let lp_meta_fail = market::get_lp_metadata(fail_market);
        
        market::remove_liquidity(user, pass_market, primary_fungible_store::balance(signer::address_of(user), lp_meta_pass));
        market::remove_liquidity(user, fail_market, primary_fungible_store::balance(signer::address_of(user), lp_meta_fail));

        // 6. Recover Collateral
        let balance_before = primary_fungible_store::balance(signer::address_of(user), collateral_meta);
        
        // User has FAIL tokens from initial minting (100) and PASS tokens (100 initial + 50 extra)
        // Redeem PASS set
        vault::redeem_cancelled_tokens(user, prop_addr, 150 * scale, true);
        // Redeem FAIL set
        vault::redeem_cancelled_tokens(user, prop_addr, 100 * scale, false);
        
        let balance_after = primary_fungible_store::balance(signer::address_of(user), collateral_meta);
        assert!(balance_after == balance_before + 250 * scale, 2);
    }
}
