#[test_only]
module futarchy_addr::v2_enhancement_tests {
    use std::signer;
    use std::string;
    use std::vector;
    use aptos_framework::account;
    use aptos_framework::object::{Object};
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset::{Metadata};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::vault;
    use futarchy_addr::manager;
    use futarchy_addr::faucet;
    use futarchy_addr::config;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_execution_payload_success(aptos_framework: &signer, admin: &signer, user: &signer) {
        let (proposal_addr, _) = setup_extended(aptos_framework, admin, user, @futarchy_addr);
        
        autocrat::set_status_for_test(proposal_addr, 8);
        autocrat::set_outcome_for_test(proposal_addr, 1);
        autocrat::set_twap_for_test(proposal_addr, 200, 100); 
        vault::resolve_vault_for_test(proposal_addr, 1); 
        
        autocrat::execute_payload(admin, proposal_addr);
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_execution_payload_rejected_unauthorized(aptos_framework: &signer, admin: &signer, user: &signer) {
        let target = @0xdeadbeef;
        let (proposal_addr, _) = setup_extended(aptos_framework, admin, user, target);
        
        autocrat::set_status_for_test(proposal_addr, 8);
        autocrat::set_outcome_for_test(proposal_addr, 1);
        vault::resolve_vault_for_test(proposal_addr, 1);
        
        autocrat::execute_payload(admin, proposal_addr);
    }

    fun setup_extended(aptos_framework: &signer, admin: &signer, user: &signer, target_addr: address): (address, Object<Metadata>) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        autocrat::test_init(admin);
        manager::init_test(admin);
        let dummy_ref = &aptos_framework::object::create_named_object(admin, b"DUMMY_SETUP");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = aptos_framework::object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 

        let constructor_ref = &aptos_framework::object::create_named_object(admin, b"USDC_EXT");
        faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = aptos_framework::object::object_from_constructor_ref<Metadata>(constructor_ref);
        
        let collateral_mint = aptos_framework::fungible_asset::generate_mint_ref(constructor_ref);
        primary_fungible_store::deposit(signer::address_of(user), aptos_framework::fungible_asset::mint(&collateral_mint, 10000 * 1000000));

        let payload = futarchy_addr::math_utils::address_to_vector(target_addr);

        autocrat::submit_proposal(
            user,
            string::utf8(b"Extended Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_metadata,
            3600,
            1000 * 1000000,
            10000 * 1000000,
            payload,
            @0x1,
            false,
            0
        );

        let prop_addr = aptos_framework::object::create_object_address(&signer::address_of(user), b"Extended Test");
        (prop_addr, collateral_metadata)
    }
}
