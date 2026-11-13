#[test_only]
module futarchy_addr::listing_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::timestamp;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Metadata, MintRef};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::manager;
    use futarchy_addr::faucet;
    use futarchy_addr::config;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_permissionless_listing_fee_collection(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (collateral_meta, mint_ref) = setup_test(aptos_framework, admin, user);
        
        let treasury_addr = @futarchy_addr;
        let listing_fee = 10 * 1000000;
        
        // 1. Initial balances
        let user_addr = signer::address_of(user);
        let user_balance_before = primary_fungible_store::balance(user_addr, collateral_meta);
        let treasury_balance_before = primary_fungible_store::balance(treasury_addr, collateral_meta);
        
        // 2. Submit proposal as user (should pay fee + initial collateral)
        // Initial collateral for market seeding: 1000 USDC
        let initial_collateral = 1000 * 1000000;
        
        autocrat::submit_proposal(
            user,
            string::utf8(b"Listing Fee Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_meta,
            3600,
            initial_collateral,
            (initial_collateral as u128) * 10,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        
        // 3. Verify fee taken and transferred to treasury
        assert!(primary_fungible_store::balance(user_addr, collateral_meta) == user_balance_before - listing_fee - (initial_collateral * 2), 1);
        assert!(primary_fungible_store::balance(treasury_addr, collateral_meta) == treasury_balance_before + listing_fee, 2);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_admin_listing_fee_waiver(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (collateral_meta, _) = setup_test(aptos_framework, admin, user);
        
        let treasury_addr = @futarchy_addr;
        let treasury_balance_before = primary_fungible_store::balance(treasury_addr, collateral_meta);
        
        let initial_collateral = 1000 * 1000000;
        autocrat::submit_proposal(
            admin,
            string::utf8(b"Admin Waiver Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_meta,
            3600,
            initial_collateral,
            (initial_collateral as u128) * 10,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        
        // Verify NO fee transferred to treasury, but seeding cost is paid
        assert!(primary_fungible_store::balance(treasury_addr, collateral_meta) == treasury_balance_before - (2 * initial_collateral), 3);
    }

    fun setup_test(aptos_framework: &signer, admin: &signer, user: &signer): (Object<Metadata>, MintRef) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        manager::init_test(admin);

        // Create collateral
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);
        let collateral_mint = aptos_framework::fungible_asset::generate_mint_ref(constructor_ref);
        
        // Fund user and admin
        primary_fungible_store::deposit(signer::address_of(user), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        primary_fungible_store::deposit(signer::address_of(admin), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        
        (collateral_metadata, collateral_mint)
    }
}
