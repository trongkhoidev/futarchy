module futarchy_addr::manager {
    use aptos_framework::account::{Self, SignerCapability};
    use std::signer;

    friend futarchy_addr::autocrat;
    friend futarchy_addr::executor;

    /// Seed for the resource account
    const SEED: vector<u8> = b"aptos_futarchy";

    struct ModuleData has key {
        signer_cap: SignerCapability,
    }

    struct ExecutionRegistry has key {
        whitelisted_addresses: vector<address>,
    }

    /// This function is called by the publisher to initialize the resource account.
    /// It should be part of the `init_module` if possible, but often we use a separate
    /// script or entry function to initialize the resource account if we're using
    /// the Aptos `resource_account` pattern.
    fun init_module(admin: &signer) {
        let (_resource_signer, resource_signer_cap) = account::create_resource_account(admin, SEED);

        move_to(admin, ModuleData {
            signer_cap: resource_signer_cap,
        });

        // Initialize with default whitelist: @futarchy_addr and @0x1
        let whitelisted_addresses = std::vector::empty<address>();
        std::vector::push_back(&mut whitelisted_addresses, @futarchy_addr);
        std::vector::push_back(&mut whitelisted_addresses, @0x1);

        move_to(admin, ExecutionRegistry {
            whitelisted_addresses,
        });

        // Additional initialization can happen here using the resource_signer
    }

    #[view]
    public fun get_resource_address(): address {
        account::create_resource_address(&@futarchy_addr, SEED)
    }

    public(friend) fun get_signer(): signer acquires ModuleData {
        let module_data = borrow_global<ModuleData>(@futarchy_addr);
        account::create_signer_with_capability(&module_data.signer_cap)
    }

    #[view]
    public fun is_whitelisted(addr: address): bool acquires ExecutionRegistry {
        let registry = borrow_global<ExecutionRegistry>(@futarchy_addr);
        std::vector::contains(&registry.whitelisted_addresses, &addr)
    }

    /// Admin can add new addresses to the whitelist.
    /// User requested "System Proposal" logic for expansion, 
    /// but for now we'll allow admin to seed it.
    public entry fun add_to_whitelist(admin: &signer, addr: address) acquires ExecutionRegistry {
        let sender = signer::address_of(admin);
        assert!(sender == @futarchy_addr || sender == get_resource_address(), 1);
        let registry = borrow_global_mut<ExecutionRegistry>(@futarchy_addr);
        if (!std::vector::contains(&registry.whitelisted_addresses, &addr)) {
            std::vector::push_back(&mut registry.whitelisted_addresses, addr);
        };
    }

    #[test_only]
    public fun get_signer_for_test(): signer acquires ModuleData {
        get_signer()
    }

    #[test_only]
    public fun init_test(admin: &signer) {
        init_module(admin);
    }
}
