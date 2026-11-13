#[test_only]
module futarchy_addr::twap_tuning_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::timestamp;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::faucet;
    use futarchy_addr::config;
    use futarchy_addr::math_utils as math;
    use aptos_framework::fungible_asset::Metadata;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    #[expected_failure(abort_code = 107, location = futarchy_addr::autocrat)]
    fun test_min_window_enforcement(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        autocrat::test_init(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_TWAP");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 
        autocrat::update_global_config(admin, 0, 3600, 500, signer::address_of(admin));
        config::update_config(admin, signer::address_of(admin), @0x1, 3600, 0, 86400);
        
        faucet::init_faucet(admin);
        let collateral_meta = faucet::get_collateral_metadata();
        faucet::claim(user); // Fund user

        // 3600 is default minimum. Try 1800.
        autocrat::submit_proposal(
            user,
            string::utf8(b"Short Window"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_meta,
            1800, 
            100 * 1000000,
            1000 * 1000000,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_pass_premium_requirement(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        autocrat::test_init(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_TWAP_2");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 
        autocrat::update_global_config(admin, 0, 3600, 500, signer::address_of(admin));
        config::update_config(admin, signer::address_of(admin), @0x1, 0, 0, 86400);
        
        faucet::init_faucet(admin);
        let collateral_meta = faucet::get_collateral_metadata();
        faucet::claim(user); // Fund user
        let scale = math::get_scale();

        // Submit proposal with 1 hour window
        autocrat::submit_proposal(
            user,
            string::utf8(b"Premium Test"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_meta,
            3600, 
            100 * 1000000,
            1000 * 1000000,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Premium Test");
        
        // Setup TWAPs: Pass is slightly better than Fail, but less than 5% better.
        // Fail TWAP = 1.0, Pass TWAP = 1.03 (3% better)
        // 5% premium means Pass needs to be > 1.05
        
        autocrat::set_status_for_test(prop_addr, 1); // STATUS_TRADING
        autocrat::set_twap_for_test(prop_addr, 103 * scale, 100 * scale);
        
        // Advance time past window
        timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 4000);
        
        // Finalize
        autocrat::finalize_proposal(admin, prop_addr);
        
        // Should be REJECTED (status 5) because 3% < 5% premium
        assert!(autocrat::get_proposal_status(prop_addr) == 5, 1);
        
        // Now try with 6% premium
        autocrat::submit_proposal(
            user,
            string::utf8(b"Premium Success"),
            string::utf8(b""), b"TICK", b"CAT",
            collateral_meta,
            3600, 
            100 * 1000000,
            1000 * 1000000,
            std::vector::empty<u8>(),
            @0x1,
            false,
            0
        );
        let prop_addr2 = object::create_object_address(&signer::address_of(user), b"Premium Success");
        autocrat::set_twap_for_test(prop_addr2, 106000 * scale, 100000 * scale);
        timestamp::update_global_time_for_test_secs(timestamp::now_seconds() + 4000);
        autocrat::finalize_proposal(admin, prop_addr2);
        
        // Should be RESOLVED (status 3)
        assert!(autocrat::get_proposal_status(prop_addr2) == 3, 2);
    }
}
