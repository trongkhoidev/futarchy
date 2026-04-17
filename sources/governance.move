module futarchy_addr::governance {
    use std::signer;
    use aptos_framework::timestamp;
    use aptos_std::table::{Self, Table};

    /// Error codes
    const ERR_NOT_AUTHORIZED: u64 = 1;
    const ERR_ALREADY_DELEGATED: u64 = 2;
    const ERR_NOT_DELEGATED: u64 = 3;
    const ERR_NO_POWER: u64 = 4;

    struct GovToken has key {
        balance: u64,
    }

    struct VetoDelegation has key {
        delegate: address,
        amount: u64,
        delegated_at: u64,
    }

    struct VetoRegistry has key {
        total_delegated_power: Table<address, u128>,
        total_delegated_power_sum: u128,
        total_supply: u128, // Simulated total governance supply
    }

    fun init_module(admin: &signer) {
        move_to(admin, VetoRegistry {
            total_delegated_power: table::new<address, u128>(),
            total_delegated_power_sum: 0,
            total_supply: 1000000 * 1000000, // 1M tokens mock
        });
    }

    public entry fun mint_gov_tokens(account: &signer, amount: u64) acquires VetoRegistry, GovToken {
        let addr = signer::address_of(account);
        if (!exists<GovToken>(addr)) {
            move_to(account, GovToken { balance: amount });
        } else {
            let tokens = borrow_global_mut<GovToken>(addr);
            tokens.balance = tokens.balance + amount;
        };
        // Update total supply for simulation
        let registry = borrow_global_mut<VetoRegistry>(@futarchy_addr);
        registry.total_supply = registry.total_supply + (amount as u128);
    }

    public entry fun delegate_veto(account: &signer, delegate_addr: address, amount: u64) acquires GovToken, VetoRegistry {
        let user_addr = signer::address_of(account);
        let tokens = borrow_global_mut<GovToken>(user_addr);
        assert!(tokens.balance >= amount, ERR_NO_POWER);
        assert!(!exists<VetoDelegation>(user_addr), ERR_ALREADY_DELEGATED);

        tokens.balance = tokens.balance - amount;
        move_to(account, VetoDelegation {
            delegate: delegate_addr,
            amount,
            delegated_at: timestamp::now_seconds(),
        });

        let registry = borrow_global_mut<VetoRegistry>(@futarchy_addr);
        let current_power = if (table::contains(&registry.total_delegated_power, delegate_addr)) {
            *table::borrow(&registry.total_delegated_power, delegate_addr)
        } else {
            0
        };
        table::upsert(&mut registry.total_delegated_power, delegate_addr, current_power + (amount as u128));
        registry.total_delegated_power_sum = registry.total_delegated_power_sum + (amount as u128);
    }

    public entry fun revoke_delegation(account: &signer) acquires GovToken, VetoDelegation, VetoRegistry {
        let user_addr = signer::address_of(account);
        assert!(exists<VetoDelegation>(user_addr), ERR_NOT_DELEGATED);
        
        let VetoDelegation { delegate, amount, delegated_at: _ } = move_from<VetoDelegation>(user_addr);
        
        let tokens = borrow_global_mut<GovToken>(user_addr);
        tokens.balance = tokens.balance + amount;

        let registry = borrow_global_mut<VetoRegistry>(@futarchy_addr);
        let current_power = *table::borrow(&registry.total_delegated_power, delegate);
        table::upsert(&mut registry.total_delegated_power, delegate, current_power - (amount as u128));
        registry.total_delegated_power_sum = registry.total_delegated_power_sum - (amount as u128);
    }
    #[view]
    public fun is_veto_threshold_met(delegate_addr: address): bool acquires VetoRegistry {
        let registry = borrow_global<VetoRegistry>(@futarchy_addr);
        if (!table::contains(&registry.total_delegated_power, delegate_addr)) return false;
        let power = *table::borrow(&registry.total_delegated_power, delegate_addr);
        power * 10000 >= registry.total_supply * 3333
    }

    #[view]
    public fun get_veto_power(delegate_addr: address): u128 acquires VetoRegistry {
        let registry = borrow_global<VetoRegistry>(@futarchy_addr);
        if (!table::contains(&registry.total_delegated_power, delegate_addr)) return 0;
        *table::borrow(&registry.total_delegated_power, delegate_addr)
    }

    #[view]
    public fun get_total_supply(): u128 acquires VetoRegistry {
        borrow_global<VetoRegistry>(@futarchy_addr).total_supply
    }

    #[test_only]
    public fun init_test(admin: &signer) {
        init_module(admin);
    }
}
