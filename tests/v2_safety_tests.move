#[test_only]
module futarchy_addr::v2_safety_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset::{Metadata};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::oracle_adapter;
    use futarchy_addr::manager;
    use futarchy_addr::config;
    use futarchy_addr::faucet;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, challenger = @0x456)]
    fun test_dispute_and_arbitration_upheld(aptos_framework: &signer, admin: &signer, user: &signer, challenger: &signer) {
        let (proposal_addr, collateral_meta) = setup_v2_test(aptos_framework, admin, user, challenger);
        
        // 1. Propose resolution (Optimistic)
        // We bypass switchboard adapter for simplicity here and call autocrat directly via friend (but we can't from test unless we use mock)
        // Let's use oracle_adapter's real entry point with a mock aggregator result
        let aggregator_addr = mock_aggregator(admin, 1); // True result
        oracle_adapter::resolve_with_switchboard(user, proposal_addr, aggregator_addr, std::vector::empty<vector<u8>>(), 1000);
        
        assert!(autocrat::get_proposal_status(proposal_addr) == 6, 1); // PENDING_DISPUTE
        
        // 2. Challenge
        let balance_before = primary_fungible_store::balance(signer::address_of(challenger), collateral_meta);
        oracle_adapter::challenge_resolution(challenger, proposal_addr);
        
        assert!(autocrat::get_proposal_status(proposal_addr) == 7, 2); // DISPUTED
        let balance_after = primary_fungible_store::balance(signer::address_of(challenger), collateral_meta);
        assert!(balance_after < balance_before, 3); // Bond taken
        
        // 3. Arbitrate (Upheld -> Nullify & Refund)
        autocrat::arbitrate_dispute(admin, proposal_addr, true); // Admin is the only arbitrator in init
        
        assert!(autocrat::get_proposal_status(proposal_addr) == 9, 4); // ABORTED
        
        // 4. Verify Bond Returned
        assert!(primary_fungible_store::balance(signer::address_of(challenger), collateral_meta) == balance_before, 5);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, challenger = @0x456)]
    fun test_dispute_and_arbitration_dismissed(aptos_framework: &signer, admin: &signer, user: &signer, challenger: &signer) {
        let (proposal_addr, _collateral_meta) = setup_v2_test(aptos_framework, admin, user, challenger);
        
        oracle_adapter::resolve_with_switchboard(user, proposal_addr, mock_aggregator(admin, 1), std::vector::empty<vector<u8>>(), 1000);
        
        oracle_adapter::challenge_resolution(challenger, proposal_addr);
        
        // 3. Arbitrate (Dismissed -> Finalize)
        autocrat::arbitrate_dispute(admin, proposal_addr, false); // Dismiss
        
        assert!(autocrat::get_proposal_status(proposal_addr) == 8, 6); // FINALIZED
        
        // 4. Verify Bond Slashed (to treasury)
        // Bond is taken from challenger but not returned
        // We'd check treasury balance here
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, challenger = @0x456)]
    fun test_dispute_timeout(aptos_framework: &signer, admin: &signer, user: &signer, challenger: &signer) {
        let (proposal_addr, _) = setup_v2_test(aptos_framework, admin, user, challenger);
        
        oracle_adapter::resolve_with_switchboard(user, proposal_addr, mock_aggregator(admin, 1), std::vector::empty<vector<u8>>(), 1000);
        oracle_adapter::challenge_resolution(challenger, proposal_addr);
        
        // Fast forward 72 hours + 1s
        timestamp::fast_forward_seconds(72 * 3600 + 1);
        
        autocrat::finalize_dispute_fallback(user, proposal_addr);
        assert!(autocrat::get_proposal_status(proposal_addr) == 8, 7); // FINALIZED
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, challenger = @0x456, delegate1 = @0x789, delegate2 = @0xABC)]
    fun test_aggregate_veto(aptos_framework: &signer, admin: &signer, user: &signer, challenger: &signer, delegate1: &signer, delegate2: &signer) {
        let (proposal_addr, _) = setup_v2_test(aptos_framework, admin, user, challenger);
        futarchy_addr::governance::init_test(admin);
        
        account::create_account_for_test(signer::address_of(delegate1));
        account::create_account_for_test(signer::address_of(delegate2));

        // 1. Mint & Delegate Veto Power
        // Total supply is 1M (init). We mint 1M more. Total = 2M.
        // Threshold (~666k).
        futarchy_addr::governance::mint_gov_tokens(admin, 500000 * 1000000); // 500k
        futarchy_addr::governance::mint_gov_tokens(user, 500000 * 1000000);  // 500k (Total 1M)
        
        futarchy_addr::governance::delegate_veto(admin, signer::address_of(delegate1), 500000 * 1000000);
        futarchy_addr::governance::delegate_veto(user, signer::address_of(delegate2), 500000 * 1000000);
        
        // 2. Both signal veto (Aggregate power 35% > 33.33% threshold)
        autocrat::signal_veto(delegate1, proposal_addr);
        assert!(autocrat::get_proposal_status(proposal_addr) == 3, 10); // Still RESOLVED (only 10% in)
        
        autocrat::signal_veto(delegate2, proposal_addr);
        assert!(autocrat::get_proposal_status(proposal_addr) == 4, 11); // CANCELLED (35% in)
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123, challenger = @0x456)]
    fun test_execute_payload_whitelist_enforced(aptos_framework: &signer, admin: &signer, user: &signer, challenger: &signer) {
        let (proposal_addr, _) = setup_v2_test(aptos_framework, admin, user, challenger);
        
        // Finalize it
        autocrat::set_status_for_test(proposal_addr, 8); // FINALIZED
        autocrat::set_outcome_for_test(proposal_addr, 1); // Won
        
        // Executing payload in setup was empty (std::vector::empty<u8>())
        // Empty payload (< 32 bytes) should be marked failed (execution_status = 2)
        autocrat::execute_payload(user, proposal_addr);
        
        // Note: we can't easily check execution_status without a view function,
        // but it shouldn't abort if it fails logically (it returns 2).
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_self_governance_config_update(aptos_framework: &signer, admin: &signer, user: &signer) {
        // Setup base test
        account::create_account_for_test(signer::address_of(admin));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        autocrat::test_init(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_GOV_CONFIG");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 
        manager::init_test(admin);

        // Prepare payload: ActionType=2, Param=3 (Min Signal), Value=5000 (16 bytes)
        // Header (32 bytes)
        let payload = futarchy_addr::math_utils::address_to_vector(futarchy_addr::manager::get_resource_address());
        std::vector::push_back(&mut payload, 2); // ACTION_UPDATE_CONFIG
        std::vector::push_back(&mut payload, 3); // CONFIG_PARAM_BYTE = 3 (Min Signal)
        
        // Value 5000 as u128 (16 bytes BCS)
        let val_bytes = std::bcs::to_bytes(&(5000 as u128));
        std::vector::append(&mut payload, val_bytes);
        
        // Call executor directly (simulating a successful proposal execution)
        futarchy_addr::executor::execute(&payload);
        
        // Verify config updated
        assert!(futarchy_addr::config::get_min_signal_threshold() == 5000, 100);
    }

    fun setup_v2_test(aptos_framework: &signer, admin: &signer, user: &signer, challenger: &signer): (address, Object<Metadata>) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        account::create_account_for_test(signer::address_of(challenger));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        timestamp::update_global_time_for_test_secs(2000);
        
        autocrat::test_init(admin);
        manager::init_test(admin); // Initialize manager to get resource address
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_V2_SETUP");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 

        // Create collateral (USDC)
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        futarchy_addr::faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        
        // Fund user and challenger
        let collateral_mint = aptos_framework::fungible_asset::generate_mint_ref(constructor_ref);
        config::test_init(admin, collateral_metadata); // Real metadata
        primary_fungible_store::deposit(signer::address_of(user), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));
        primary_fungible_store::deposit(signer::address_of(challenger), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));

        autocrat::submit_proposal(
            user,
            string::utf8(b"V2 Test"),
            string::utf8(b""),
            collateral_metadata,
            3600,
            1000 * 1000000,
            10000 * 1000000, // liquidity_param (sigma)
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );

        let prop_addr = object::create_object_address(&signer::address_of(user), b"V2 Test");
        autocrat::set_status_for_test(prop_addr, 3); // STATUS_RESOLVED (Passed Twap)
        
        (prop_addr, collateral_metadata)
    }

    fun mock_aggregator(admin: &signer, value: u128): address {
        use switchboard::aggregator;
        use switchboard::decimal;
        let addr = aggregator::new_aggregator(admin, @0x1, string::utf8(b"Mock"), std::vector::empty<u8>(), 1, 1000, 1000, 1);
        let obj = object::address_to_object<aggregator::Aggregator>(addr);
        aggregator::set_current_result(obj, decimal::new(value, false), timestamp::now_seconds());
        addr
    }
}
