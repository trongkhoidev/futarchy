#[test_only]
module futarchy_addr::v2_economic_tests {
    use std::signer;
    use std::string;
    use aptos_framework::account;
    use aptos_framework::object;
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset::{Self, Metadata};
    use aptos_framework::primary_fungible_store;
    
    use futarchy_addr::autocrat;
    use futarchy_addr::vault;
    use futarchy_addr::market;
    use futarchy_addr::config;
    use futarchy_addr::faucet;

    #[test(aptos_framework = @0x1, admin = @futarchy_addr, user = @0x123)]
    fun test_dynamic_volatility_fees(aptos_framework: &signer, admin: &signer, user: &signer) {
        account::create_account_for_test(signer::address_of(admin));
        account::create_account_for_test(signer::address_of(user));
        timestamp::set_time_has_started_for_testing(aptos_framework);
        timestamp::update_global_time_for_test_secs(2000);
        
        autocrat::test_init(admin);
        let dummy_ref = &object::create_named_object(admin, b"DUMMY_ECON");
        faucet::create_faucet_asset_for_test(dummy_ref);
        let dummy_meta = object::object_from_constructor_ref<Metadata>(dummy_ref);
        config::test_init(admin, dummy_meta); 
        
        let constructor_ref = &object::create_named_object(admin, b"USDC");
        futarchy_addr::faucet::create_faucet_asset_for_test(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);
        let collateral_mint = fungible_asset::generate_mint_ref(constructor_ref);
        primary_fungible_store::deposit(signer::address_of(user), fungible_asset::mint(&collateral_mint, 10000 * 1000000));

        autocrat::submit_proposal(user, string::utf8(b"Fee Test"), string::utf8(b""), b"TICK", b"CAT", collateral_metadata, 3600, 1000 * 1000000, 10000 * 1000000, std::vector::empty<u8>(), @0x1, false, 0);
        let prop_addr = object::create_object_address(&signer::address_of(user), b"Fee Test");
        let pass_market = autocrat::get_pass_market_addr(prop_addr);
        
        timestamp::update_global_time_for_test_secs(3000);
        vault::mint_pass_tokens(user, prop_addr, 100 * 1000000);
        
        let bal_before = primary_fungible_store::balance(signer::address_of(user), autocrat::get_pass_yes_meta(prop_addr));
        market::swap(user, pass_market, true, 100 * 1000000, 0);
        let amount_out_slow = primary_fungible_store::balance(signer::address_of(user), autocrat::get_pass_yes_meta(prop_addr)) - bal_before;
        
        timestamp::update_global_time_for_test_secs(3005);
        vault::mint_pass_tokens(user, prop_addr, 100 * 1000000);
        let bal_before2 = primary_fungible_store::balance(signer::address_of(user), autocrat::get_pass_yes_meta(prop_addr));
        market::swap(user, pass_market, true, 100 * 1000000, 0);
        let amount_out_fast = primary_fungible_store::balance(signer::address_of(user), autocrat::get_pass_yes_meta(prop_addr)) - bal_before2;
        
        assert!(amount_out_fast < amount_out_slow, 1);
    }

}
