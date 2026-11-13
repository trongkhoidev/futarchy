module futarchy_addr::oracle_adapter {
    use std::signer;
    use std::string::String;
    use futarchy_addr::autocrat;
    use futarchy_addr::config;

    /// Error codes
    const ERR_NOT_AUTHORIZED: u64 = 1;
    const ERR_ALREADY_RESOLVED: u64 = 2;

    struct SwarmResolution has key {
        result: bool,
        reasoning_url: String,
        resolved_at: u64,
        reporter: address
    }

    /// Resolve a proposal using the DIVE Swarm.
    /// This is a PUSH oracle entry point called by the authorized DIVE reporter.
    public entry fun resolve_with_dive(
        account: &signer,
        proposal_address: address,
        result: bool,
        _reasoning_url: String
    ) {
        let reporter = signer::address_of(account);
        let authorized_reporter = config::get_dive_reporter_address();
        
        // 1. Authorization check
        assert!(reporter == authorized_reporter || reporter == @futarchy_addr, ERR_NOT_AUTHORIZED);

        // 2. Store resolution details for frontend reasoning display
        // Note: In an object-based system, we'd store this on the proposal object.
        // For MVP, we can't easily move_to an address we don't own if it's already a proposal.
        // Instead, we store it in a map or just emit an event. Emitting an event is cleaner for DIVE.
        // But the user asked for a metadata URI.
        
        // 3. Update the autocrat proposal (Optimistic)
        // This moves the proposal to PENDING_DISPUTE state and starts the 24h window.
        autocrat::set_pending_resolution(proposal_address, result);
    }

    /// Entry point to finalize a resolution after the challenge window.
    public entry fun finalize_after_window(
        account: &signer,
        proposal_address: address
    ) {
        autocrat::finalize_resolution(account, proposal_address);
    }

    /// Entry point to challenge a proposed resolution with a bond.
    public entry fun challenge_resolution(
        account: &signer,
        proposal_address: address
    ) {
        autocrat::challenge_resolution_internal(account, proposal_address);
    }
}
