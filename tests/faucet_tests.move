#[test_only]
module futarchy_addr::faucet_tests {
    use std::signer;
    use aptos_framework::timestamp;
    use aptos_framework::account;
    use futarchy_addr::faucet;

    #[test(admin = @futarchy_addr, aptos_framework = @0x1)]
    fun test_faucet_lifecycle(admin: &signer, aptos_framework: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        
        // Setup admin account
        account::create_account_for_test(signer::address_of(admin));
        
        // Initialize faucet
        faucet::init_faucet(admin);
        
        // Fast forward to allow first claim
        timestamp::fast_forward_seconds(100000);

        let user = &account::create_account_for_test(@0x123);
        
        // Claim 1
        faucet::claim(user);
        assert!(faucet::get_amount_per_claim() == 1000 * 1000000, 0);

        // Claim 2 immediately should fail
        // Note: In unit tests, we can't easily assert abort codes without #[expected_failure]
    }

    #[test(admin = @futarchy_addr, aptos_framework = @0x1, user = @0x123)]
    #[expected_failure(abort_code = 3, location = faucet)] // ERR_COOLDOWN_ACTIVE
    fun test_cooldown_fail(admin: &signer, aptos_framework: &signer, user: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        faucet::init_faucet(admin);
        timestamp::fast_forward_seconds(100000);
        faucet::claim(user);
        faucet::claim(user); // Should fail
    }

    #[test(admin = @futarchy_addr, aptos_framework = @0x1, user = @0x123)]
    fun test_cooldown_pass_after_time(admin: &signer, aptos_framework: &signer, user: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        faucet::init_faucet(admin);
        timestamp::fast_forward_seconds(100000);
        faucet::claim(user);
        
        // Fast forward 24 hours + 1 second
        timestamp::fast_forward_seconds(86401);
        faucet::claim(user); // Should succeed
    }

    #[test(admin = @futarchy_addr, aptos_framework = @0x1, user = @0x123)]
    #[expected_failure(abort_code = 4, location = faucet)] // ERR_MAX_TOTAL_CLAIMED
    fun test_max_cap_fail(admin: &signer, aptos_framework: &signer, user: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        faucet::init_faucet(admin);
        timestamp::fast_forward_seconds(100000);
        
        // Set max cap to 1500 (1.5 claims)
        faucet::update_faucet_config(admin, 1000 * 1000000, 0, 1500 * 1000000, false);
        
        faucet::claim(user);
        faucet::claim(user); // Should fail (total would be 2000 > 1500)
    }

    #[test(admin = @futarchy_addr, aptos_framework = @0x1, user = @0x123)]
    #[expected_failure(abort_code = 5, location = faucet)] // ERR_PAUSED
    fun test_pause(admin: &signer, aptos_framework: &signer, user: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        
        faucet::init_faucet(admin);
        timestamp::fast_forward_seconds(100000);
        faucet::update_faucet_config(admin, 1000 * 1000000, 86400, 10000 * 1000000, true);
        
        faucet::claim(user); // Should fail
    }
}
