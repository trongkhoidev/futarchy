#[test_only]
module futarchy_addr::market_tests {
    use std::signer;
    use std::string;
    use std::option;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    use aptos_framework::timestamp;
    use futarchy_addr::market;
    use futarchy_addr::math_utils as math;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_swap_flow(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);

        let yes_ref = &object::create_named_object(admin, b"YES");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            yes_ref,
            option::none(),
            string::utf8(b"YES"),
            string::utf8(b"Y"),
            6,
            string::utf8(b""),
            string::utf8(b"")
        );
        let yes_metadata = object::object_from_constructor_ref<Metadata>(yes_ref);
        let yes_mint = fungible_asset::generate_mint_ref(yes_ref);

        let no_ref = &object::create_named_object(admin, b"NO");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            no_ref,
            option::none(),
            string::utf8(b"NO"),
            string::utf8(b"N"),
            6,
            string::utf8(b""),
            string::utf8(b"")
        );
        let no_metadata = object::object_from_constructor_ref<Metadata>(no_ref);
        let no_mint = fungible_asset::generate_mint_ref(no_ref);

        let scale = math::get_scale();
        let pool_addr = market::create_pool(
            admin,
            yes_metadata,
            no_metadata,
            10000 * scale,
            1000 * scale,
            1000 * scale,
            signer::address_of(admin),
            string::utf8(b"TEST_POOL")
        );

        primary_fungible_store::deposit(pool_addr, fungible_asset::mint(&yes_mint, (1000 * scale as u64)));
        primary_fungible_store::deposit(pool_addr, fungible_asset::mint(&no_mint, (1000 * scale as u64)));
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&no_mint, (100 * scale as u64)));

        let (p_yes, _p_no) = market::get_prices(pool_addr);
        assert!(p_yes > 490000000000 && p_yes < 510000000000, 1);

        market::swap(user, pool_addr, true, (100 * scale as u64), 0);
        assert!(primary_fungible_store::balance(signer::address_of(user), no_metadata) == 0, 2);
        let user_yes = primary_fungible_store::balance(signer::address_of(user), yes_metadata);
        assert!(user_yes > 0, 3);
        
        let (p_yes_after, _) = market::get_prices(pool_addr);
        assert!(p_yes_after >= p_yes, 4);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_liquidity_flow(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);

        let yes_ref = &object::create_named_object(admin, b"YES_L");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(yes_ref, option::none(), string::utf8(b"YES"), string::utf8(b"Y"), 6, string::utf8(b""), string::utf8(b""));
        let yes_metadata = object::object_from_constructor_ref<Metadata>(yes_ref);
        let yes_mint = fungible_asset::generate_mint_ref(yes_ref);

        let no_ref = &object::create_named_object(admin, b"NO_L");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(no_ref, option::none(), string::utf8(b"NO"), string::utf8(b"N"), 6, string::utf8(b""), string::utf8(b""));
        let no_metadata = object::object_from_constructor_ref<Metadata>(no_ref);
        let no_mint = fungible_asset::generate_mint_ref(no_ref);

        let scale = math::get_scale();
        let pool_addr = market::create_pool(admin, yes_metadata, no_metadata, 10000 * scale, 1000 * scale, 1000 * scale, signer::address_of(admin), string::utf8(b"TEST_POOL"));
        primary_fungible_store::deposit(pool_addr, fungible_asset::mint(&yes_mint, (1000 * scale as u64)));
        primary_fungible_store::deposit(pool_addr, fungible_asset::mint(&no_mint, (1000 * scale as u64)));

        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&yes_mint, (500 * scale as u64)));
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&no_mint, (500 * scale as u64)));
        
        market::add_liquidity(user, pool_addr, (500 * scale as u64), (500 * scale as u64));
        let (p_yes, _) = market::get_prices(pool_addr);
        assert!(p_yes > 490000000000 && p_yes < 510000000000, 5);

        market::remove_liquidity(user, pool_addr, (500 * scale as u64));
        assert!(primary_fungible_store::balance(signer::address_of(user), yes_metadata) == (500 * scale as u64), 6);
        assert!(primary_fungible_store::balance(signer::address_of(user), no_metadata) == (500 * scale as u64), 7);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_fee_collection_audit(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);

        let yes_ref = &object::create_named_object(admin, b"YES_F");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(yes_ref, option::none(), string::utf8(b"YES"), string::utf8(b"Y"), 6, string::utf8(b""), string::utf8(b""));
        let yes_metadata = object::object_from_constructor_ref<Metadata>(yes_ref);
        let yes_mint = fungible_asset::generate_mint_ref(yes_ref);

        let no_ref = &object::create_named_object(admin, b"NO_F");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(no_ref, option::none(), string::utf8(b"NO"), string::utf8(b"N"), 6, string::utf8(b""), string::utf8(b""));
        let no_metadata = object::object_from_constructor_ref<Metadata>(no_ref);
        let no_mint = fungible_asset::generate_mint_ref(no_ref);

        let scale = math::get_scale();
        let pool_addr = market::create_pool(admin, yes_metadata, no_metadata, 10000 * scale, 1000 * scale, 1000 * scale, signer::address_of(admin), string::utf8(b"FEE_POOL"));
        primary_fungible_store::deposit(pool_addr, fungible_asset::mint(&yes_mint, (1000 * scale as u64)));
        primary_fungible_store::deposit(pool_addr, fungible_asset::mint(&no_mint, (1000 * scale as u64)));

        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&no_mint, (1000 * scale as u64)));
        market::swap(user, pool_addr, true, (1000 * scale as u64), 0);
        
        let (_, fee_no) = market::get_accumulated_fees(pool_addr);
        assert!(fee_no > 0, 10);
        
        let bal_before = primary_fungible_store::balance(signer::address_of(admin), no_metadata);
        market::withdraw_protocol_fees(admin, pool_addr);
        let bal_after = primary_fungible_store::balance(signer::address_of(admin), no_metadata);
        assert!(bal_after > bal_before, 11);
    }
}
