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
    
    use switchboard::aggregator;
    use switchboard::decimal;
    
    use futarchy_addr::oracle_adapter;
    use futarchy_addr::autocrat;
    use futarchy_addr::config;
    use futarchy_addr::faucet;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_resolve_success(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, aggregator_addr) = setup_test(aptos_framework, admin, user);
        
        // Mock a positive result (1.0)
        let aggregator_obj = object::address_to_object<aggregator::Aggregator>(aggregator_addr);
        aggregator::set_current_result(aggregator_obj, decimal::new(1, false), timestamp::now_seconds());
        
        // Resolve
        oracle_adapter::resolve_with_switchboard(
            user,
            proposal_addr,
            aggregator_addr,
            std::vector::empty<vector<u8>>(),
            100 // max_staleness_seconds
        );
        
        assert!(autocrat::get_proposal_status(proposal_addr) == 6, 1);

        // Fast forward
        timestamp::fast_forward_seconds(86401);

        oracle_adapter::finalize_after_window(user, proposal_addr);

        assert!(autocrat::get_proposal_status(proposal_addr) == 8, 2);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    #[expected_failure(abort_code = 1, location = futarchy_addr::oracle_adapter)]
    fun test_resolve_stale(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, aggregator_addr) = setup_test(aptos_framework, admin, user);
        
        // Mock a result from 1000 seconds ago
        let now = timestamp::now_seconds();
        let aggregator_obj = object::address_to_object<aggregator::Aggregator>(aggregator_addr);
        aggregator::set_current_result(aggregator_obj, decimal::new(1, false), now - 1000);
        
        // Resolve with 100s staleness tolerance -> should fail
        oracle_adapter::resolve_with_switchboard(
            user,
            proposal_addr,
            aggregator_addr,
            std::vector::empty<vector<u8>>(),
            100
        );
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_resolve_multi_consensus(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, aggregator_addr1) = setup_test(aptos_framework, admin, user);
        
        // Create 2 more aggregators
        let aggregator_addr2 = aggregator::new_aggregator(admin, @0x1, string::utf8(b"A2"), std::vector::empty<u8>(), 1, 1000, 1000, 1);
        let aggregator_addr3 = aggregator::new_aggregator(admin, @0x1, string::utf8(b"A3"), std::vector::empty<u8>(), 1, 1000, 1000, 1);

        // Setup results: A1=True, A2=False, A3=True -> Majority True
        let now = timestamp::now_seconds();
        aggregator::set_current_result(object::address_to_object<aggregator::Aggregator>(aggregator_addr1), decimal::new(1, false), now);
        aggregator::set_current_result(object::address_to_object<aggregator::Aggregator>(aggregator_addr2), decimal::new(0, false), now);
        aggregator::set_current_result(object::address_to_object<aggregator::Aggregator>(aggregator_addr3), decimal::new(1, false), now);

        let addrs = std::vector::empty<address>();
        std::vector::push_back(&mut addrs, aggregator_addr1);
        std::vector::push_back(&mut addrs, aggregator_addr2);
        std::vector::push_back(&mut addrs, aggregator_addr3);

        let data = std::vector::empty<vector<vector<u8>>>();
        std::vector::push_back(&mut data, std::vector::empty<vector<u8>>());
        std::vector::push_back(&mut data, std::vector::empty<vector<u8>>());
        std::vector::push_back(&mut data, std::vector::empty<vector<u8>>());

        oracle_adapter::resolve_with_multi_switchboard(
            user,
            proposal_addr,
            addrs,
            data,
            100
        );

        assert!(autocrat::get_proposal_status(proposal_addr) == 6, 11);
        timestamp::fast_forward_seconds(86401);
        oracle_adapter::finalize_after_window(user, proposal_addr);
        assert!(autocrat::get_proposal_status(proposal_addr) == 8, 10);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    #[expected_failure(abort_code = 2, location = futarchy_addr::oracle_adapter)]
    fun test_resolve_no_consensus(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, aggregator_addr1) = setup_test(aptos_framework, admin, user);
        let aggregator_addr2 = aggregator::new_aggregator(admin, @0x1, string::utf8(b"A2"), std::vector::empty<u8>(), 1, 1000, 1000, 1);

        let now = timestamp::now_seconds();
        aggregator::set_current_result(object::address_to_object<aggregator::Aggregator>(aggregator_addr1), decimal::new(1, false), now);
        aggregator::set_current_result(object::address_to_object<aggregator::Aggregator>(aggregator_addr2), decimal::new(0, false), now);

        let addrs = std::vector::empty<address>();
        std::vector::push_back(&mut addrs, aggregator_addr1);
        std::vector::push_back(&mut addrs, aggregator_addr2);

        let data = std::vector::empty<vector<vector<u8>>>();
        std::vector::push_back(&mut data, std::vector::empty<vector<u8>>());
        std::vector::push_back(&mut data, std::vector::empty<vector<u8>>());

        oracle_adapter::resolve_with_multi_switchboard(user, proposal_addr, addrs, data, 100);
    }

    fun setup_test(aptos_framework: &signer, admin: &signer, user: &signer): (address, address) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        timestamp::update_global_time_for_test_secs(2000);
        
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
        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&mint_ref, 100 * 1000000));

        autocrat::submit_proposal(
            user,
            string::utf8(b"Test Proposal"),
            string::utf8(b"Test Metric"),
            collateral_metadata,
            3600,
            1000,
            10000, // Sigma
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );

        let seed_bytes = b"Test Proposal";
        let proposal_addr = object::create_object_address(&signer::address_of(user), seed_bytes);
        autocrat::set_status_for_test(proposal_addr, 3);
        
        let aggregator_addr = aggregator::new_aggregator(
            admin,
            @0x1,
            string::utf8(b"Test Aggregator"),
            std::vector::empty<u8>(),
            1,
            1000,
            1000,
            1
        );

        (proposal_addr, aggregator_addr)
    }
}
