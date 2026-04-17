module futarchy_addr::market {
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, MintRef, BurnRef};
    use aptos_framework::primary_fungible_store;
    use futarchy_addr::math_utils as math;
    use futarchy_addr::gaussian;
    use std::signer;
    use std::string::{Self, String};
    use std::option;

    use aptos_framework::event;
    use aptos_framework::timestamp;
    
    friend futarchy_addr::autocrat;

    #[event]
    struct SwapEvent has drop, store {
        pool_address: address,
        user: address,
        is_buy_yes: bool,
        amount_in: u64,
        amount_out: u64,
        fee_amount: u64,
    }

    /// Error codes
    const ERR_POOL_NOT_FOUND: u64 = 1;
    const ERR_INSUFFICIENT_RESERVES: u64 = 2;
    const ERR_SLIPPAGE_EXCEEDED: u64 = 3;
    const ERR_NOT_ADMIN: u64 = 4;

    struct LiquidityPool has key {
        yes_metadata: Object<Metadata>,
        no_metadata: Object<Metadata>,
        lp_metadata: Object<Metadata>,
        lp_mint_ref: MintRef,
        lp_burn_ref: BurnRef,
        yes_reserve: u64,
        no_reserve: u64,
        liquidity_param: u128,      // σ parameter (L) for Gaussian invariant
        total_lp_shares: u64,
        fee_rate_bps: u64,          // Total swap fee in basis points
        protocol_fee_share: u128,   // BPS of the fee that goes to treasury (e.g. 1000 = 10%)
        treasury_address: address,
        accumulated_protocol_fees_yes: u64,
        accumulated_protocol_fees_no: u64,
        cumulative_volume: u128,
        k: math::I128,              // Φ⁻¹(1 - x/L) + Φ⁻¹(1 - y/L)
        last_price_yes: u128,
        last_price_timestamp: u64,
        base_fee_rate_bps: u64,
        max_fee_rate_bps: u64,
        volatility_multiplier: u64,  // Scaling for Δprice / Δtime
        extend_ref: object::ExtendRef,
    }

    /// Internal function to initialize a new pool as a separate object.
    public fun create_pool(

        creator: &signer,
        yes_metadata: Object<Metadata>,
        no_metadata: Object<Metadata>,
        liquidity_param: u128,
        initial_x: u128,
        initial_y: u128,
        treasury_address: address,
        seed_prefix: String
    ): address {
        let scale = math::get_scale();
        
        // Calculate initial k
        let val_x = math::div( (initial_x as u128), liquidity_param );
        let val_y = math::div( (initial_y as u128), liquidity_param );
        let inv_x = gaussian::inv_cdf(scale - val_x);
        let inv_y = gaussian::inv_cdf(scale - val_y);
        
        // k = inv_x + inv_y
        let k_val = math::i128_add(inv_x, inv_y);

        // Create the pool object (Sticky to allow FA metadata)
        let constructor_ref = &object::create_sticky_object(signer::address_of(creator));
        let pool_signer = &object::generate_signer(constructor_ref);
        let pool_addr = signer::address_of(pool_signer);
        let extend_ref = object::generate_extend_ref(constructor_ref);

        // Make the Pool object itself a Fungible Asset for LP tokens
        let lp_name = string::utf8(b"FLP-");
        string::append(&mut lp_name, seed_prefix);
        if (string::length(&lp_name) > 31) {
            lp_name = string::sub_string(&lp_name, 0, 31);
        };
        primary_fungible_store::create_primary_store_enabled_fungible_asset(
            constructor_ref,
            option::none(),
            lp_name,
            string::utf8(b"FLP"), // Futarchy LP
            6, // Standard 6 decimals
            string::utf8(b""),
            string::utf8(b""),
        );

        let lp_mint_ref = fungible_asset::generate_mint_ref(constructor_ref);
        let lp_burn_ref = fungible_asset::generate_burn_ref(constructor_ref);
        let lp_metadata = object::object_from_constructor_ref<Metadata>(constructor_ref);

        // Mint initial LP shares to the creator
        primary_fungible_store::deposit(signer::address_of(creator), fungible_asset::mint(&lp_mint_ref, (initial_x as u64)));

        move_to(pool_signer, LiquidityPool {
            yes_metadata,
            no_metadata,
            lp_metadata,
            lp_mint_ref,
            lp_burn_ref,
            yes_reserve: (initial_x as u64),
            no_reserve: (initial_y as u64),
            liquidity_param,
            total_lp_shares: (initial_x as u64),
            fee_rate_bps: 5,
            protocol_fee_share: 1000, // 10%
            treasury_address,
            accumulated_protocol_fees_yes: 0,
            accumulated_protocol_fees_no: 0,
            cumulative_volume: 0,
            k: k_val,
            last_price_yes: 500000000000, // Initial 0.5
            last_price_timestamp: aptos_framework::timestamp::now_seconds(),
            base_fee_rate_bps: 5,         // 0.05%
            max_fee_rate_bps: 150,        // 1.5% cap
            volatility_multiplier: 100,  // Standard multiplier
            extend_ref,
        });

        pool_addr
    }

    /// Swap YES tokens for NO tokens or vice versa.
    public entry fun swap(
        account: &signer,
        pool_address: address,
        is_buy_yes: bool,
        amount_in: u64,
        min_amount_out: u64
    ) acquires LiquidityPool {
        let pool = borrow_global_mut<LiquidityPool>(pool_address);
        let scale = math::get_scale();
        
        // 1. Calculate Dynamic Fee
        let current_time = aptos_framework::timestamp::now_seconds();
        let (current_p_yes, _) = calculate_prices_internal(pool);
        let dynamic_fee_rate = calculate_volatility_fee(pool, current_p_yes, current_time);
        
        let fee = ( (amount_in as u128) * (dynamic_fee_rate as u128) ) / 10000;
        let amount_after_fee = amount_in - (fee as u64);
        
        let pool_signer = object::generate_signer_for_extending(&pool.extend_ref);
        let amount_out: u64;
        
        if (is_buy_yes) {
            let y_new = pool.no_reserve + amount_after_fee;

            let val_y_new = math::div( (y_new as u128), pool.liquidity_param );
            let inv_y_new = gaussian::inv_cdf(scale - val_y_new);
            let target = math::i128_sub(pool.k, inv_y_new);
            let phi_target = gaussian::cdf(target);
            let val_x_new = scale - phi_target;
            let x_new = (math::mul(val_x_new, pool.liquidity_param) as u64);
            
            assert!(pool.yes_reserve > x_new, ERR_INSUFFICIENT_RESERVES);
            amount_out = pool.yes_reserve - x_new;
            assert!(amount_out >= min_amount_out, ERR_SLIPPAGE_EXCEEDED);
            
            primary_fungible_store::transfer(account, pool.no_metadata, pool_address, amount_in);
            primary_fungible_store::transfer(&pool_signer, pool.yes_metadata, signer::address_of(account), amount_out);
            
            // Collect protocol fee from the total fee
            let protocol_fee = ( (fee * pool.protocol_fee_share) / 10000 as u64 );
            pool.accumulated_protocol_fees_no = pool.accumulated_protocol_fees_no + protocol_fee;
            
            pool.yes_reserve = x_new;
            pool.no_reserve = pool.no_reserve + (amount_in - protocol_fee);
        } else {

            let x_new = pool.yes_reserve + amount_after_fee;
            let val_x_new = math::div( (x_new as u128), pool.liquidity_param );
            let inv_x_new = gaussian::inv_cdf(scale - val_x_new);
            let target = math::i128_sub(pool.k, inv_x_new);
            let phi_target = gaussian::cdf(target);
            let val_y_new = scale - phi_target;
            let y_new = (math::mul(val_y_new, pool.liquidity_param) as u64);
            
            assert!(pool.no_reserve > y_new, ERR_INSUFFICIENT_RESERVES);
            amount_out = pool.no_reserve - y_new;
            assert!(amount_out >= min_amount_out, ERR_SLIPPAGE_EXCEEDED);
            
            primary_fungible_store::transfer(account, pool.yes_metadata, pool_address, amount_in);
            primary_fungible_store::transfer(&pool_signer, pool.no_metadata, signer::address_of(account), amount_out);
            
            // Collect protocol fee from the total fee
            let protocol_fee = ( (fee * pool.protocol_fee_share) / 10000 as u64 );
            pool.accumulated_protocol_fees_yes = pool.accumulated_protocol_fees_yes + protocol_fee;
            
            pool.yes_reserve = pool.yes_reserve + (amount_in - protocol_fee);
            pool.no_reserve = y_new;
        };
        
        pool.cumulative_volume = pool.cumulative_volume + (amount_in as u128);
        
        // Update price tracker
        let (new_p_yes, _) = calculate_prices_internal(pool);
        pool.last_price_yes = new_p_yes;
        pool.last_price_timestamp = current_time;

        event::emit(SwapEvent {
            pool_address,
            user: signer::address_of(account),
            is_buy_yes,
            amount_in,
            amount_out,
            fee_amount: (fee as u64),
        });
    }

    fun calculate_volatility_fee(pool: &LiquidityPool, current_price: u128, current_time: u64): u64 {
        if (current_time <= pool.last_price_timestamp) return pool.base_fee_rate_bps;
        
        let time_delta = (current_time - pool.last_price_timestamp as u128);
        let price_delta = if (current_price > pool.last_price_yes) {
            current_price - pool.last_price_yes
        } else {
            pool.last_price_yes - current_price
        };
        
        // velocity = delta_price / delta_time (price is scale 10^12)
        // fee_increase = velocity * multiplier / scale
        let velocity = price_delta / time_delta;
        let increase = ( (velocity * (pool.volatility_multiplier as u128)) / 1000000000000 as u128 );
        
        let total_fee = (pool.base_fee_rate_bps as u128) + increase;
        if (total_fee > (pool.max_fee_rate_bps as u128)) {
            pool.max_fee_rate_bps
        } else {
            (total_fee as u64)
        }
    }

    /// Add liquidity to the pool.
    public entry fun add_liquidity(
        account: &signer,
        pool_address: address,
        amount_yes: u64,
        amount_no: u64
    ) acquires LiquidityPool {
        let pool = borrow_global_mut<LiquidityPool>(pool_address);
        
        let shares: u64;
        if (pool.total_lp_shares == 0) {
            shares = amount_yes; // Initial shares
        } else {
            let shares_x = ( (amount_yes as u128) * (pool.total_lp_shares as u128) / (pool.yes_reserve as u128) as u64);
            let shares_y = ( (amount_no as u128) * (pool.total_lp_shares as u128) / (pool.no_reserve as u128) as u64);
            shares = if (shares_x < shares_y) { shares_x } else { shares_y };
        };
        
        assert!(shares > 0, 0);
        
        // Update liquidity parameter proportionally
        if (pool.total_lp_shares > 0) {
            pool.liquidity_param = pool.liquidity_param + (pool.liquidity_param * (shares as u128) / (pool.total_lp_shares as u128));
        };
        // If total_lp_shares == 0, liquidity_param is already set from create_pool or we should initialize it.
        // Actually create_pool initializes it.
        
        primary_fungible_store::transfer(account, pool.yes_metadata, pool_address, amount_yes);
        primary_fungible_store::transfer(account, pool.no_metadata, pool_address, amount_no);
        
        pool.yes_reserve = pool.yes_reserve + amount_yes;
        pool.no_reserve = pool.no_reserve + amount_no;
        pool.total_lp_shares = pool.total_lp_shares + shares;
        
        // Mint LP tokens to the user
        primary_fungible_store::deposit(signer::address_of(account), fungible_asset::mint(&pool.lp_mint_ref, shares));
    }

    /// Remove liquidity from the pool.
    public entry fun remove_liquidity(
        account: &signer,
        pool_address: address,
        shares: u64
    ) acquires LiquidityPool {
        let pool = borrow_global_mut<LiquidityPool>(pool_address);
        assert!(shares <= pool.total_lp_shares, 0);
        
        let amount_yes = ( (shares as u128) * (pool.yes_reserve as u128) / (pool.total_lp_shares as u128) as u64);
        let amount_no = ( (shares as u128) * (pool.no_reserve as u128) / (pool.total_lp_shares as u128) as u64);
        
        // Update liquidity parameter proportionally
        pool.liquidity_param = pool.liquidity_param - (pool.liquidity_param * (shares as u128) / (pool.total_lp_shares as u128));
        
        // Burn LP tokens from user
        fungible_asset::burn_from(&pool.lp_burn_ref, primary_fungible_store::ensure_primary_store_exists(signer::address_of(account), pool.lp_metadata), shares);

        let pool_signer = object::generate_signer_for_extending(&pool.extend_ref);
        primary_fungible_store::transfer(&pool_signer, pool.yes_metadata, signer::address_of(account), amount_yes);
        primary_fungible_store::transfer(&pool_signer, pool.no_metadata, signer::address_of(account), amount_no);
        
        pool.yes_reserve = pool.yes_reserve - amount_yes;
        pool.no_reserve = pool.no_reserve - amount_no;
        pool.total_lp_shares = pool.total_lp_shares - shares;
    }

    #[view]
    public fun get_prices(pool_address: address): (u128, u128) acquires LiquidityPool {
        let pool = borrow_global<LiquidityPool>(pool_address);
        calculate_prices_internal(pool)
    }

    fun calculate_prices_internal(pool: &LiquidityPool): (u128, u128) {
        let scale = math::get_scale();
        
        let val_x = math::div( (pool.yes_reserve as u128), pool.liquidity_param );
        let val_y = math::div( (pool.no_reserve as u128), pool.liquidity_param );
        
        let inv_x = gaussian::inv_cdf(scale - val_x);
        let inv_y = gaussian::inv_cdf(scale - val_y);
        
        let pdf_x = gaussian::pdf(inv_x);
        let pdf_y = gaussian::pdf(inv_y);
        
        if (pdf_x + pdf_y == 0) return (scale / 2, scale / 2);
        
        let p_yes = math::mul_div(pdf_y, scale, pdf_x + pdf_y);
        let p_no = scale - p_yes;
        
        (p_yes, p_no)
    }

    #[view]
    public fun get_yes_meta(pool_address: address): Object<Metadata> acquires LiquidityPool {
        borrow_global<LiquidityPool>(pool_address).yes_metadata
    }

    #[view]
    public fun get_cumulative_volume(pool_address: address): u128 acquires LiquidityPool {
        borrow_global<LiquidityPool>(pool_address).cumulative_volume
    }

    #[view]
    public fun get_accumulated_fees(pool_address: address): (u64, u64) acquires LiquidityPool {
        let pool = borrow_global<LiquidityPool>(pool_address);
        (pool.accumulated_protocol_fees_yes, pool.accumulated_protocol_fees_no)
    }

    #[view]
    public fun get_reserves(pool_address: address): (u64, u64) acquires LiquidityPool {
        let pool = borrow_global<LiquidityPool>(pool_address);
        (pool.yes_reserve, pool.no_reserve)
    }

    #[view]
    public fun get_lp_metadata(pool_address: address): Object<Metadata> acquires LiquidityPool {
        borrow_global<LiquidityPool>(pool_address).lp_metadata
    }

    #[view]
    public fun get_liquidity_param(pool_address: address): u128 acquires LiquidityPool {
        borrow_global<LiquidityPool>(pool_address).liquidity_param
    }

    /// Admin function to withdraw accumulated protocol fees.
    public entry fun withdraw_protocol_fees(
        admin: &signer,
        pool_address: address
    ) acquires LiquidityPool {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_ADMIN);
        let pool = borrow_global_mut<LiquidityPool>(pool_address);
        
        let pool_signer = object::generate_signer_for_extending(&pool.extend_ref);
        
        if (pool.accumulated_protocol_fees_yes > 0) {
            primary_fungible_store::transfer(&pool_signer, pool.yes_metadata, pool.treasury_address, pool.accumulated_protocol_fees_yes);
            pool.accumulated_protocol_fees_yes = 0;
        };
        
        if (pool.accumulated_protocol_fees_no > 0) {
            primary_fungible_store::transfer(&pool_signer, pool.no_metadata, pool.treasury_address, pool.accumulated_protocol_fees_no);
            pool.accumulated_protocol_fees_no = 0;
        };
    }

    /// Update pool parameters like fee rate or treasury address.
    public entry fun update_pool_parameters(
        admin: &signer,
        pool_address: address,
        new_base_fee_rate_bps: u64,
        new_max_fee_rate_bps: u64,
        new_volatility_multiplier: u64,
        new_protocol_fee_share: u128,
        new_treasury_address: address
    ) acquires LiquidityPool {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_ADMIN);
        let pool = borrow_global_mut<LiquidityPool>(pool_address);
        pool.base_fee_rate_bps = new_base_fee_rate_bps;
        pool.max_fee_rate_bps = new_max_fee_rate_bps;
        pool.volatility_multiplier = new_volatility_multiplier;
        pool.protocol_fee_share = new_protocol_fee_share;
        pool.treasury_address = new_treasury_address;
    }

    /// Update the liquidity parameter (sigma) and recompute the invariant k.
    public entry fun update_liquidity_parameter(
        admin: &signer,
        pool_address: address,
        new_liquidity_param: u128
    ) acquires LiquidityPool {
        assert!(signer::address_of(admin) == @futarchy_addr, ERR_NOT_ADMIN);
        let pool = borrow_global_mut<LiquidityPool>(pool_address);
        
        let scale = math::get_scale();
        pool.liquidity_param = new_liquidity_param;
        
        // k = Φ⁻¹(1 - x/L) + Φ⁻¹(1 - y/L)
        let val_x = math::div( (pool.yes_reserve as u128), pool.liquidity_param );
        let val_y = math::div( (pool.no_reserve as u128), pool.liquidity_param );
        let inv_x = gaussian::inv_cdf(scale - val_x);
        let inv_y = gaussian::inv_cdf(scale - val_y);
        
        pool.k = math::i128_add(inv_x, inv_y);
    }
    spec calculate_volatility_fee {
        pragma aborts_if_is_partial;
        ensures result >= pool.base_fee_rate_bps;
        ensures result <= pool.max_fee_rate_bps;
    }

    spec swap {
        pragma aborts_if_is_partial;
        let pool = global<LiquidityPool>(pool_address);
        aborts_if !exists<LiquidityPool>(pool_address);
        
        let now = timestamp::spec_now_seconds();
        // Ensure cumulative_volume is strictly increasing
        ensures global<LiquidityPool>(pool_address).cumulative_volume == pool.cumulative_volume + amount_in;
        // Ensure last_price_timestamp is updated
        ensures global<LiquidityPool>(pool_address).last_price_timestamp == now;
    }
}

