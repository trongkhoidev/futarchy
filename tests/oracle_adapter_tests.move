#[test_only]
module futarchy_addr::oracle_adapter_tests {
    use std::signer;
    use std::string;
    use std::option;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::oracle_adapter;
    use futarchy_addr::autocrat;
    use futarchy_addr::config;
    use futarchy_addr::faucet;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, reporter = @0x1)]
    fun test_resolve_with_dive_success(aptos_framework: &signer, admin: &signer, user: &signer, reporter: &signer) {
        let proposal_addr = setup_test(aptos_framework, admin, user);
        
        // Resolve via authorized DIVE reporter (@0x1)
        oracle_adapter::resolve_with_dive(
            reporter,
            proposal_addr,
            true, // Result: Yes
            string::utf8(b"ipfs://reasoning_link")
        );
        
        assert!(autocrat::get_proposal_status(proposal_addr) == 6, 1); // PENDING_DISPUTE
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    #[expected_failure(abort_code = 1, location = futarchy_addr::oracle_adapter)]
    fun test_resolve_dive_unauthorized(aptos_framework: &signer, admin: &signer, user: &signer) {
        let proposal_addr = setup_test(aptos_framework, admin, user);
        
        // Random user attempts to resolve -> should fail
        oracle_adapter::resolve_with_dive(
            user,
            proposal_addr,
            true,
            string::utf8(b"")
        );
    }

    fun setup_test(aptos_framework: &signer, admin: &signer, user: &signer): address {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_ORACLE");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 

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

        autocrat::submit_proposal(
            user,
            string::utf8(b"Test Proposal"),
            string::utf8(b"Test Metric"), b"TICK", b"CAT",
            collateral_metadata,
            3600,
            1000,
            10000,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );

        let proposal_addr = object::create_object_address(&signer::address_of(user), b"Test Proposal");
        autocrat::set_status_for_test(proposal_addr, 3);
        proposal_addr
    }
}
