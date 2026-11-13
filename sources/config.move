module futarchy_addr::config {
    use std::signer;
    use aptos_framework::object::Object;
    use aptos_framework::fungible_asset::Metadata;
    
    friend futarchy_addr::dispatcher;

    /// Error codes
    const ERR_NOT_AUTHORIZED: u64 = 1;

    struct GovernanceConfig has key {
        treasury_address: address,
        usdc_metadata: Object<Metadata>,
        dive_reporter_address: address,
        arbitration_panel: vector<address>,
        min_trading_window_seconds: u64,
        min_signal_threshold: u128,
        dispute_window_seconds: u64,
    }

    /// Initializes the global configuration.
    /// This should be called by the module publisher once.
    public entry fun initialize(
        admin: &signer,
        treasury_address: address,
        usdc_metadata: Object<Metadata>,
        dive_reporter_address: address,
        arbitration_panel: vector<address>,
        min_trading_window_seconds: u64,
        min_signal_threshold: u128,
        dispute_window_seconds: u64,
    ) {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_AUTHORIZED);
        
        move_to(admin, GovernanceConfig {
            treasury_address,
            usdc_metadata,
            dive_reporter_address,
            arbitration_panel,
            min_trading_window_seconds,
            min_signal_threshold,
            dispute_window_seconds,
        });
    }

    #[test_only]
    public fun test_init(admin: &signer, usdc: Object<Metadata>) {
        if (!exists<GovernanceConfig>(signer::address_of(admin))) {
            move_to(admin, GovernanceConfig {
                treasury_address: signer::address_of(admin),
                usdc_metadata: usdc,
                dive_reporter_address: @0x1,
                arbitration_panel: std::vector::singleton(signer::address_of(admin)),
                min_trading_window_seconds: 3600,
                min_signal_threshold: 1000,
                dispute_window_seconds: 86400,
            });
        };
    }

    #[view]
    public fun get_treasury_address(): address acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).treasury_address
    }

    #[view]
    public fun get_usdc_metadata(): Object<Metadata> acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).usdc_metadata
    }

    #[view]
    public fun get_dive_reporter_address(): address acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).dive_reporter_address
    }

    #[view]
    public fun get_arbitration_panel(): vector<address> acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).arbitration_panel
    }

    #[view]
    public fun get_min_trading_window(): u64 acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).min_trading_window_seconds
    }

    #[view]
    public fun get_min_signal_threshold(): u128 acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).min_signal_threshold
    }

    #[view]
    public fun get_dispute_window(): u64 acquires GovernanceConfig {
        borrow_global<GovernanceConfig>(@futarchy_addr).dispute_window_seconds
    }

    /// Admin function to update the configuration.
    public entry fun update_config(
        admin: &signer,
        treasury_address: address,
        dive_reporter_address: address,
        min_trading_window_seconds: u64,
        min_signal_threshold: u128,
        dispute_window_seconds: u64,
    ) acquires GovernanceConfig {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_AUTHORIZED);
        let config = borrow_global_mut<GovernanceConfig>(@futarchy_addr);
        config.treasury_address = treasury_address;
        config.dive_reporter_address = dive_reporter_address;
        config.min_trading_window_seconds = min_trading_window_seconds;
        config.min_signal_threshold = min_signal_threshold;
        config.dispute_window_seconds = dispute_window_seconds;
    }

    public(friend) fun set_treasury_address(addr: address) acquires GovernanceConfig {
        borrow_global_mut<GovernanceConfig>(@futarchy_addr).treasury_address = addr;
    }

    public(friend) fun set_min_trading_window(window: u64) acquires GovernanceConfig {
        borrow_global_mut<GovernanceConfig>(@futarchy_addr).min_trading_window_seconds = window;
    }

    public(friend) fun set_min_signal_threshold(threshold: u128) acquires GovernanceConfig {
        borrow_global_mut<GovernanceConfig>(@futarchy_addr).min_signal_threshold = threshold;
    }

    public(friend) fun set_dispute_window(window: u64) acquires GovernanceConfig {
        borrow_global_mut<GovernanceConfig>(@futarchy_addr).dispute_window_seconds = window;
    }

    public(friend) fun set_arbitration_panel(panel: vector<address>) acquires GovernanceConfig {
        borrow_global_mut<GovernanceConfig>(@futarchy_addr).arbitration_panel = panel;
    }

}
