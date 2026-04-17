#[test_only]
module futarchy_addr::v2_security_audit_tests {
    use std::signer;
    use std::string;
    use std::option;
    use std::vector;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    use aptos_framework::timestamp;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::vault;
    use futarchy_addr::market;
    use futarchy_addr::oracle_adapter;
    use futarchy_addr::faucet;
    use futarchy_addr::config;

    const ERR_INVARIANT_VIOLATION: u64 = 1001;
    const ERR_ISOLATION_FAILURE: u64 = 1002;
    const ERR_YIELD_CALC_MISMATCH: u64 = 1003;

    // --- Helpers ---

    fun setup_test(aptos_framework: &signer, admin: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        faucet::init_faucet(admin);
        let collateral_meta = faucet::get_collateral_metadata();
        config::test_init(admin, collateral_meta);
        autocrat::test_init(admin);
        faucet::update_faucet_config(admin, 1000 * 1000000, 0, 1000000 * 1000000, false);
    }

    // --- 1. Atomic Vault & Tokenomics Integrity ---

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_4_token_minting_and_invariants(aptos_framework: &signer, admin: &signer, user: &signer) {
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        
        let collateral_meta = faucet::get_collateral_metadata();
        faucet::claim(user);
        
        let amount = 100 * 1000000;
        autocrat::submit_proposal(user, string::utf8(b"Tokenomics Test"), string::utf8(b"Metric"), collateral_meta, 3600, amount, (amount as u128) * 10, vector::empty<u8>(), @0x1, false, 0);
        
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Tokenomics Test");
        
        // At this point, autocrat has minted 100 tokens to markets.
        // Let's mint 1 extra unit manually.
        let extra = 1 * 1000000;
        vault::mint_pass_tokens(user, prop_addr, extra);
        vault::mint_fail_tokens(user, prop_addr, extra);
        
        // Verify 4 tokens exist and have correct balances
        let pass_market = autocrat::get_pass_market_addr(prop_addr);
        let fail_market = autocrat::get_fail_market_addr(prop_addr);
        
        let py_meta = market::get_yes_meta(pass_market);
        let pn_meta = vault::get_pass_no_meta_for_test(prop_addr);
        let fy_meta = market::get_yes_meta(fail_market);
        let fn_meta = vault::get_fail_no_meta_for_test(prop_addr);
        
        assert!(primary_fungible_store::balance(signer::address_of(user), py_meta) == extra, 1);
        assert!(primary_fungible_store::balance(signer::address_of(user), pn_meta) == extra, 2);
        assert!(primary_fungible_store::balance(signer::address_of(user), fy_meta) == extra, 3);
        assert!(primary_fungible_store::balance(signer::address_of(user), fn_meta) == extra, 4);

        // Verification of Invariant: If we burn 1 YES and 1 NO, we MUST get exactly 1 collateral back.
        let bal_before = primary_fungible_store::balance(signer::address_of(user), collateral_meta);
        vault::redeem_both_tokens(user, prop_addr, extra);
        let bal_after = primary_fungible_store::balance(signer::address_of(user), collateral_meta);
        assert!(bal_after == bal_before + 2 * extra, ERR_INVARIANT_VIOLATION); // Both PASS and FAIL sets were minted and redeemed
    }

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_annulment_logic_principal_recovery(aptos_framework: &signer, admin: &signer, user: &signer) {
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        let collateral_meta = faucet::get_collateral_metadata();
        faucet::claim(user);

        faucet::claim(user);
        faucet::claim(user);
        faucet::claim(user); // Need 2010 mUSDC for 1000 prop + fee
        let amount = 1000 * 1000000;
        autocrat::submit_proposal(user, string::utf8(b"Annulment Test"), string::utf8(b""), collateral_meta, 3600, amount, (amount as u128) * 10, vector::empty<u8>(), @0x1, false, 0);
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Annulment Test");

        // FAIL tokens should be annulled. User should have 1000 FAIL YES and 1000 FAIL NO from initial seeding.
        // Let's mint some more as User BEFORE resolution.
        vault::mint_fail_tokens(user, prop_addr, 500 * 1000000);

        // Force Finalize as PASS
        timestamp::fast_forward_seconds(3601);
        autocrat::set_twap_for_test(prop_addr, 600000000000, 400000000000); // PASS > FAIL
        autocrat::set_status_for_test(prop_addr, 3); // STATUS_RESOLVED
        vault::resolve_vault_for_test(prop_addr, 1); // Outcome: PASS (1)

        // FAIL set is now annulled
        let bal_before = primary_fungible_store::balance(signer::address_of(user), collateral_meta);
        vault::redeem_annulled_tokens(user, prop_addr, 500 * 1000000);
        let bal_after = primary_fungible_store::balance(signer::address_of(user), collateral_meta);
        
        assert!(bal_after == bal_before + 497500000, 5); // 99.5% principal back (0.5% fee)
    }

    // --- 2. Dual-Collateral Isolation & Yield ---

    // --- 3. Governance & Settlement lifecycle ---

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_dispute_and_arbitration_lifecycle(aptos_framework: &signer, admin: &signer, user: &signer) {
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        let collateral_meta = faucet::get_collateral_metadata();
        faucet::claim(user);

        faucet::claim(user);
        faucet::claim(user);
        faucet::claim(user);
        faucet::claim(user);
        faucet::claim(user); // More claims for safety
        autocrat::submit_proposal(user, string::utf8(b"Dispute Test"), string::utf8(b""), collateral_meta, 3600, 1000 * 1000000, 10000 * 1000000, vector::empty<u8>(), @0x1, false, 0);
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Dispute Test");

        timestamp::fast_forward_seconds(3601);
        autocrat::set_outcome_for_test(prop_addr, 1); // PASS
        autocrat::set_status_for_test(prop_addr, 3); // STATUS_RESOLVED
        
        // Oracle Resolves
        let aggregator_addr = mock_aggregator(admin, 1);
        oracle_adapter::resolve_with_switchboard(admin, prop_addr, aggregator_addr, vector::empty(), 1000);
        assert!(autocrat::get_proposal_status(prop_addr) == 6, 8); // PENDING_DISPUTE

        // Challenge with Bond
        // Bond = max(500, 1% TVL). TVL is 2000 (Initial). 1% is 20. So bond is 500.
        faucet::claim(user);
        oracle_adapter::challenge_resolution(user, prop_addr);
        assert!(autocrat::get_proposal_status(prop_addr) == 7, 9); // DISPUTED

        // Arbitration Nullify
        autocrat::arbitrate_dispute(admin, prop_addr, true);
        assert!(autocrat::get_proposal_status(prop_addr) == 9, 10); // ABORTED

        // Verify winner tokens are useless and everyone gets refund
        // (Handled by redem_cancelled_tokens logic)
    }

    // --- 4. Edge Cases ---

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    #[expected_failure(abort_code = 101, location = futarchy_addr::vault)]
    fun test_double_redemption_fails(aptos_framework: &signer, admin: &signer, user: &signer) {
        setup_test(aptos_framework, admin);
        account::create_account_for_test(signer::address_of(user));
        let collateral_meta = faucet::get_collateral_metadata();
        faucet::claim(user);

        faucet::claim(user);
        autocrat::submit_proposal(user, string::utf8(b"Double Redeem"), string::utf8(b""), collateral_meta, 3600, 100 * 1000000, 1000 * 1000000, vector::empty<u8>(), @0x1, false, 0);
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Double Redeem");

        timestamp::fast_forward_seconds(3601);
        autocrat::set_outcome_for_test(prop_addr, 2); // FAIL
        vault::resolve_vault_for_test(prop_addr, 2);
        
        // Admin seeds FAIL tokens during submit_proposal. Let's mint some as user.
        vault::mint_pass_tokens(user, prop_addr, 10 * 1000000);
        
        // PASS set is annulled since FAIL won.
        vault::redeem_annulled_tokens(user, prop_addr, 10 * 1000000);
        // Attempting to redeem again should fail due to insufficient user balance of conditional tokens (they were burned)
        vault::redeem_annulled_tokens(user, prop_addr, 10 * 1000000);
        // Attempting to redeem again should fail due to insufficient user balance of conditional tokens (they were burned)
        vault::redeem_annulled_tokens(user, prop_addr, 10 * 1000000);
    }

    fun mock_aggregator(admin: &signer, value: u128): address {
        use switchboard::aggregator;
        use switchboard::decimal;
        let addr = aggregator::new_aggregator(admin, @0x1, string::utf8(b"Mock"), vector::empty<u8>(), 1, 1000, 1000, 1);
        let obj = object::address_to_object<aggregator::Aggregator>(addr);
        aggregator::set_current_result(obj, decimal::new(value, false), timestamp::now_seconds());
        addr
    }
}
