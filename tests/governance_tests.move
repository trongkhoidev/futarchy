#[test_only]
module futarchy_addr::governance_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::timestamp;
    use aptos_framework::object;
    use aptos_framework::fungible_asset::Metadata;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::governance;
    use futarchy_addr::manager;
    use futarchy_addr::config;
    use futarchy_addr::faucet;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user1 = @0x123, user2 = @0x456, delegate = @0x789)]
    fun test_veto_delegation_and_kill(aptos_framework: &signer, admin: &signer, user1: &signer, user2: &signer, delegate: &signer) {
        setup_test(aptos_framework, admin, user1, user2, delegate);
        
        // 1. Setup Proposal
        let prop_addr = create_proposal(user1);
        
        // 2. Mint Gov Tokens (1M total in supply, let's give users enough to reach 33%)
        // User1: 200k, User2: 150k -> Total 350k (35%)
        governance::mint_gov_tokens(user1, 200000 * 1000000);
        governance::mint_gov_tokens(user2, 150000 * 1000000);
        
        // 3. Delegate to Delegate
        governance::delegate_veto(user1, signer::address_of(delegate), 200000 * 1000000);
        governance::delegate_veto(user2, signer::address_of(delegate), 150000 * 1000000);
        
        // Verify power
        let delegated_sum = governance::get_veto_power(signer::address_of(delegate));
        let total_supply = governance::get_total_supply();
        assert!(delegated_sum == 350000 * 1000000, 1);
        
        // Let's mint more to user1 to reach > 33.33%
        governance::mint_gov_tokens(user1, 150000 * 1000000);
        // We need to revoke and redelegate because User1 already delegated.
        governance::revoke_delegation(user1);
        governance::delegate_veto(user1, signer::address_of(delegate), 350000 * 1000000); // 200k + 150k
        
        let delegated_sum = governance::get_veto_power(signer::address_of(delegate));
        let total_supply = governance::get_total_supply();
        assert!(delegated_sum == 500000 * 1000000, 2);
        assert!(total_supply == 1500000 * 1000000, 3);
        
        // 4. Finalize Proposal (No longer killed automatically, but we signal)
        timestamp::fast_forward_seconds(3601);
        autocrat::set_status_for_test(prop_addr, 3); // Force RESOLVED to test veto
        assert!(autocrat::get_proposal_status(prop_addr) == 5 || autocrat::get_proposal_status(prop_addr) == 3, 4); // REJECTED or RESOLVED

        // 5. Signal Veto
        autocrat::signal_veto(delegate, prop_addr);
        assert!(autocrat::get_proposal_status(prop_addr) == 4, 5); // STATUS_CANCELLED
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user1 = @0x123, user2 = @0x456, delegate = @0x789)]
    fun test_manual_exercise_veto(aptos_framework: &signer, admin: &signer, user1: &signer, user2: &signer, delegate: &signer) {
        setup_test(aptos_framework, admin, user1, user2, delegate);
        let prop_addr = create_proposal(user1);
        
        // Give delegate enough power (50% of supply)
        governance::mint_gov_tokens(delegate, 1000000 * 1000000);
        governance::delegate_veto(delegate, signer::address_of(delegate), 1000000 * 1000000);
        
        autocrat::signal_veto(delegate, prop_addr);
        assert!(autocrat::get_proposal_status(prop_addr) == 4, 6); // STATUS_CANCELLED
    }

    fun setup_test(aptos_framework: &signer, admin: &signer, user1: &signer, user2: &signer, delegate: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user1));
        account::create_account_for_test(signer::address_of(user2));
        account::create_account_for_test(signer::address_of(delegate));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_GOV");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 
        governance::init_test(admin);
        manager::init_test(admin);
    }

    fun create_proposal(user: &signer): address {
        let constructor_ref = &object::create_named_object(user, b"Mock Collateral");
        futarchy_addr::faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::address_to_object<Metadata>(object::create_object_address(&signer::address_of(user), b"Mock Collateral"));
        
        // Need to fund user for submission
        let collateral_mint = aptos_framework::fungible_asset::generate_mint_ref(constructor_ref);
        let user_addr = signer::address_of(user);
        aptos_framework::primary_fungible_store::deposit(user_addr, aptos_framework::fungible_asset::mint(&collateral_mint, 5000 * 1000000));

        autocrat::submit_proposal(
            user,
            string::utf8(b"Veto Test"),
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
        object::create_object_address(&user_addr, b"Veto Test")
    }
}
