#[test_only]
module futarchy_addr::vault_tests {
    use std::signer;
    use std::string;
    use std::option;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    use futarchy_addr::vault;
    use futarchy_addr::config;

    #[test(admin = @futarchy_addr, user = @0x123)]
    fun test_mint_and_redeem_both(admin: &signer, user: &signer) {
        // Setup admin and manager
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        // Create a fake collateral token
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            constructor_ref,
            option::none(),
            string::utf8(b"USDC"),
            string::utf8(b"USDC"),
            6,
            string::utf8(b""),
            string::utf8(b""),
        );
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);
        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);

        // Mint collateral to user
        let collateral_fa = fungible_asset::mint(&mint_ref, 2000);
        primary_fungible_store::deposit(signer::address_of(user), collateral_fa);

        // Initialize vault on a separate proposal object
        let proposal_constructor_ref = &object::create_named_object(admin, b"PROPOSAL_1");
        vault::initialize_vault(
            admin,
            proposal_constructor_ref,
            1,
            collateral_metadata,
            string::utf8(b"Test Proposal"),
            false,
            0
        );

        let proposal_addr = object::address_from_constructor_ref(proposal_constructor_ref);


        // Mint conditional tokens
        vault::mint_pass_tokens(user, proposal_addr, 500);
        vault::mint_fail_tokens(user, proposal_addr, 500);

        // Verify balances
        assert!(primary_fungible_store::balance(signer::address_of(user), collateral_metadata) == 1000, 1);
        
        // Redeem both tokens
        vault::redeem_both_tokens(user, proposal_addr, 500);

        // Verify balances returned
        assert!(primary_fungible_store::balance(signer::address_of(user), collateral_metadata) == 2000, 2);
    }

    #[test(admin = @futarchy_addr, user = @0x123)]
    fun test_redeem_winning(admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        let constructor_ref = &object::create_named_object(admin, b"USDC_2");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(constructor_ref, option::none(), string::utf8(b"USDC_2"), string::utf8(b"USDC_2"), 6, string::utf8(b""), string::utf8(b""));
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);
        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);

        let collateral_fa = fungible_asset::mint(&mint_ref, 3000);
        primary_fungible_store::deposit(signer::address_of(user), collateral_fa);

        let proposal_constructor_ref = &object::create_named_object(admin, b"PROPOSAL_2");
        vault::initialize_vault(admin, proposal_constructor_ref, 2, collateral_metadata, string::utf8(b"P2"), false, 0);
        let proposal_addr = object::address_from_constructor_ref(proposal_constructor_ref);


        vault::mint_pass_tokens(user, proposal_addr, 1000);
        vault::mint_fail_tokens(user, proposal_addr, 1000);

        // Resolve vault as YES (outcome 1)
        vault::resolve_vault_for_test(proposal_addr, 1);
        // Resolve metric as TRUE
        vault::resolve_metric_for_test(proposal_addr, true);

        // Redeem winning tokens (PASS-YES)
        vault::redeem_winning_token(user, proposal_addr, 1000);

        // User should have 2000 collateral back (3000 total - 1000 spent for FAIL set)
        assert!(primary_fungible_store::balance(signer::address_of(user), collateral_metadata) == 2000, 3);
        
        // User still has NO tokens, but they are from the PASS set; they are now losers.
        // Also has FAIL tokens, which are annulled. Let's redeem them too.
        vault::redeem_annulled_tokens(user, proposal_addr, 1000);
        // Balance increases further since tokens were minted 1:1:1:1
        assert!(primary_fungible_store::balance(signer::address_of(user), collateral_metadata) == 2995, 4);
    }

    #[test(admin = @futarchy_addr, user = @0x123)]
    #[expected_failure(abort_code = 102, location = futarchy_addr::vault)]
    fun test_redeem_without_resolution(admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        let constructor_ref = &object::create_named_object(admin, b"USDC_3");
        primary_fungible_store::create_primary_store_enabled_fungible_asset(constructor_ref, option::none(), string::utf8(b"USDC_3"), string::utf8(b"USDC_3"), 6, string::utf8(b""), string::utf8(b""));
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        config::test_init(admin, collateral_metadata);
        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);

        let collateral_fa = fungible_asset::mint(&mint_ref, 2000);
        primary_fungible_store::deposit(signer::address_of(user), collateral_fa);

        let proposal_constructor_ref = &object::create_named_object(admin, b"PROPOSAL_3");
        vault::initialize_vault(admin, proposal_constructor_ref, 3, collateral_metadata, string::utf8(b"P3"), false, 0);
        let proposal_addr = object::address_from_constructor_ref(proposal_constructor_ref);


        vault::mint_pass_tokens(user, proposal_addr, 1000);
        vault::mint_fail_tokens(user, proposal_addr, 1000);

        // Attempt to redeem BEFORE resolution
        vault::redeem_winning_token(user, proposal_addr, 1000);
    }
}
