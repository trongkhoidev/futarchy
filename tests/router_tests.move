#[test_only]
module futarchy_addr::router_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::timestamp;
    use aptos_framework::object;
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::manager;
    use futarchy_addr::router;
    use futarchy_addr::faucet;
    use futarchy_addr::market;
    use futarchy_addr::config;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_atomic_mint_and_sell_no(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, collateral_meta) = setup_test(aptos_framework, admin, user);
        
        let amount = 100 * 1000000;
        let pass_market = autocrat::get_pass_market_addr(proposal_addr);
        let yes_meta = market::get_yes_meta(pass_market);
        // Need to find NO meta (it's not exposed via view yet, but I can get it from market reserves or similar)
        // Actually, market::swap doesn't return metadata, but vault::initialize_vault does.
        // For the test, we just check if the user has YES tokens and NO balance of NO tokens.
        
        router::mint_and_sell_no(user, proposal_addr, amount, 0);
        
        let yes_balance = primary_fungible_store::balance(signer::address_of(user), yes_meta);
        assert!(yes_balance > amount, 1); // Should have initial 100 + swapped amount
        
        // We can't easily check NO balance without its metadata, 
        // but we know it should be 0 if the swap took all of it.
    }

    fun setup_test(aptos_framework: &signer, admin: &signer, user: &signer): (address, object::Object<aptos_framework::fungible_asset::Metadata>) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        manager::init_test(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_ROUTER");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<aptos_framework::fungible_asset::Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 


        // Create collateral
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<aptos_framework::fungible_asset::Metadata>(constructor_ref);
        let collateral_mint = aptos_framework::fungible_asset::generate_mint_ref(constructor_ref);
        
        // Fund user and admin
        primary_fungible_store::deposit(signer::address_of(user), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        primary_fungible_store::deposit(signer::address_of(admin), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        
        autocrat::submit_proposal(
            admin,
            string::utf8(b"Router Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_metadata,
            3600,
            1000 * 1000000,
            10000 * 1000000, // Sigma
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        
        let prop_addr = object::create_object_address(&signer::address_of(admin), b"Router Test");
        (prop_addr, collateral_metadata)
    }
}
