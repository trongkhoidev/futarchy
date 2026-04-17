module futarchy_addr::faucet {
    use std::signer;
    use std::string::{Self};
    use std::option;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, MintRef};
    use aptos_framework::primary_fungible_store;
    use aptos_framework::timestamp;

    /// Error codes
    const ERR_NOT_AUTHORIZED: u64 = 1;
    const ERR_ALREADY_INITIALIZED: u64 = 2;
    const ERR_COOLDOWN_ACTIVE: u64 = 3;
    const ERR_MAX_TOTAL_CLAIMED: u64 = 4;
    const ERR_PAUSED: u64 = 5;

    struct FaucetConfig has key {
        collateral_metadata: Object<Metadata>,
        mint_ref: MintRef,
        amount_per_claim: u64,
        cooldown_seconds: u64,
        max_total_claim_per_user: u64,
        is_paused: bool,
    }

    struct UserTracker has key {
        last_claim_timestamp: u64,
        total_claimed: u64,
    }

    /// Initializes the Mock Collateral token and Faucet.
    public entry fun init_faucet(admin: &signer) {
        let admin_addr = signer::address_of(admin);
        assert!(admin_addr == @futarchy_addr, ERR_NOT_AUTHORIZED);
        assert!(!exists<FaucetConfig>(admin_addr), ERR_ALREADY_INITIALIZED);

        let name = string::utf8(b"Mock Futarchy Collateral");
        let symbol = string::utf8(b"mUSDC");
        let decimals = 6;
        let icon_uri = string::utf8(b"https://cryptologos.cc/logos/usd-coin-usdc-logo.png");
        let project_uri = string::utf8(b"https://aptos.dev");

        let seed = b"mUSDC_collateral_v1";
        let constructor_ref = &object::create_named_object(admin, seed);
        
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            constructor_ref,
            option::none(),
            name,
            symbol,
            decimals,
            icon_uri,
            project_uri,
        );

        let mint_ref = fungible_asset::generate_mint_ref(constructor_ref);
        let collateral_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);

        move_to(admin, FaucetConfig {
            collateral_metadata,
            mint_ref,
            amount_per_claim: 1000 * 1000000, // 1000 mUSDC (6 decimals)
            cooldown_seconds: 86400,          // 24 hours
            max_total_claim_per_user: 10000 * 1000000, // 10,000 mUSDC
            is_paused: false,
        });
    }

    /// Claim mock tokens from the faucet.
    public entry fun claim(account: &signer) acquires FaucetConfig, UserTracker {
        let config = borrow_global<FaucetConfig>(@futarchy_addr);
        assert!(!config.is_paused, ERR_PAUSED);

        let user_addr = signer::address_of(account);
        let now = timestamp::now_seconds();

        if (!exists<UserTracker>(user_addr)) {
            assert!(config.amount_per_claim <= config.max_total_claim_per_user, ERR_MAX_TOTAL_CLAIMED);
            move_to(account, UserTracker {
                last_claim_timestamp: now,
                total_claimed: config.amount_per_claim,
            });
        } else {
            let tracker = borrow_global_mut<UserTracker>(user_addr);
            
            // Cooldown check
            assert!(now >= tracker.last_claim_timestamp + config.cooldown_seconds, ERR_COOLDOWN_ACTIVE);
            
            // Total claim cap check
            assert!(tracker.total_claimed + config.amount_per_claim <= config.max_total_claim_per_user, ERR_MAX_TOTAL_CLAIMED);

            // Update tracker
            tracker.last_claim_timestamp = now;
            tracker.total_claimed = tracker.total_claimed + config.amount_per_claim;
        };

        let tokens = fungible_asset::mint(&config.mint_ref, config.amount_per_claim);
        primary_fungible_store::deposit(user_addr, tokens);
    }

    #[view]
    public fun get_collateral_metadata(): Object<Metadata> acquires FaucetConfig {
        borrow_global<FaucetConfig>(@futarchy_addr).collateral_metadata
    }

    #[view]
    public fun get_amount_per_claim(): u64 acquires FaucetConfig {
        borrow_global<FaucetConfig>(@futarchy_addr).amount_per_claim
    }

    #[view]
    public fun get_faucet_config(): (u64, u64, u64, bool) acquires FaucetConfig {
        let config = borrow_global<FaucetConfig>(@futarchy_addr);
        (config.amount_per_claim, config.cooldown_seconds, config.max_total_claim_per_user, config.is_paused)
    }

    /// Update faucet parameters. Only admin can call.
    public entry fun update_faucet_config(
        admin: &signer,
        new_amount: u64,
        new_cooldown: u64,
        new_max_cap: u64,
        new_paused: bool
    ) acquires FaucetConfig {
        let admin_addr = signer::address_of(admin);
        assert!(admin_addr == @futarchy_addr, ERR_NOT_AUTHORIZED);
        
        let config = borrow_global_mut<FaucetConfig>(admin_addr);
        config.amount_per_claim = new_amount;
        config.cooldown_seconds = new_cooldown;
        config.max_total_claim_per_user = new_max_cap;
        config.is_paused = new_paused;
    }

    spec claim {
        pragma aborts_if_is_partial;
        let addr = signer::address_of(account);
        let config = global<FaucetConfig>(@futarchy_addr);
        let tracker = global<UserTracker>(addr);
        let now = timestamp::spec_now_seconds();

        aborts_if !exists<FaucetConfig>(@futarchy_addr);
        aborts_if config.is_paused;
        aborts_if exists<UserTracker>(addr) && now < tracker.last_claim_timestamp + config.cooldown_seconds;
        aborts_if exists<UserTracker>(addr) && tracker.total_claimed + config.amount_per_claim > config.max_total_claim_per_user;
        aborts_if !exists<UserTracker>(addr) && config.amount_per_claim > config.max_total_claim_per_user;
        
        ensures exists<UserTracker>(addr);
        let post tracker_after = global<UserTracker>(addr);
        ensures tracker_after.last_claim_timestamp == now;
        ensures tracker_after.total_claimed == (if (old(exists<UserTracker>(addr))) old(global<UserTracker>(addr).total_claimed) else 0) + config.amount_per_claim;
    }

    spec update_faucet_config {
        let admin_addr = signer::address_of(admin);
        aborts_if admin_addr != @futarchy_addr;
        aborts_if !exists<FaucetConfig>(@futarchy_addr);
    }

    #[test_only]
    public fun create_faucet_asset_for_test(constructor_ref: &object::ConstructorRef) {
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            constructor_ref,
            option::none(),
            string::utf8(b"Mock USDC"),
            string::utf8(b"mUSDC"),
            6,
            string::utf8(b""),
            string::utf8(b""),
        );
    }
}
