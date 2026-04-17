module futarchy_addr::oracle_adapter {
    use switchboard_adapter::aggregator::{Self, Aggregator};
    use switchboard_adapter::update_action;
    use switchboard_adapter::decimal;
    use futarchy_addr::autocrat;
    use aptos_framework::aptos_coin::AptosCoin;
    use aptos_framework::timestamp;
    use aptos_framework::object;

    /// Error codes
    const ERR_STALE_DATA: u64 = 1;
    const ERR_NO_CONSENSUS: u64 = 2;
    const ERR_INSUFFICIENT_AGGREGATORS: u64 = 3;

    /// Resolve a proposal's success metric using a Switchboard On-Demand aggregator.
    /// This function first updates the aggregator with the provided signed update data
    /// and then reads the result to resolve the autocrat proposal.
    public entry fun resolve_with_switchboard(
        account: &signer,
        proposal_address: address,
        aggregator_address: address,
        update_data: vector<vector<u8>>,
        max_staleness_seconds: u64
    ) {
        // 1. Process and verify the Switchboard update.
        // This function handles the TEE signature verification internally.
        update_action::run<AptosCoin>(account, update_data);

        // 2. Read the verified result from the aggregator.
        let aggregator_obj = object::address_to_object<Aggregator>(aggregator_address);
        let current_result = aggregator::current_result(aggregator_obj);
        let decimal_val = aggregator::result(&current_result);
        let timestamp_val = aggregator::timestamp(&current_result);
        
        // Unpack decimal to get numerical value (value, negative)
        let (value, _neg) = decimal::unpack(decimal_val);
        
        // 3. Staleness check
        let now = timestamp::now_seconds();
        assert!(now >= timestamp_val && now - timestamp_val <= max_staleness_seconds, ERR_STALE_DATA);
        
        // 4. Map the numerical value to a boolean result.
        // Assuming > 0 means Success/True.
        let result = value > 0;

        // 5. Update the autocrat proposal with the oracle result (Optimistic).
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

    /// Resolves a proposal using majority consensus from multiple Switchboard aggregatrors.
    /// Takes a list of aggregators and their corresponding update data.
    public entry fun resolve_with_multi_switchboard(
        account: &signer,
        proposal_address: address,
        aggregator_addresses: vector<address>,
        all_update_data: vector<vector<vector<u8>>>,
        max_staleness_seconds: u64
    ) {
        let num_aggregators = std::vector::length(&aggregator_addresses);
        assert!(num_aggregators >= 1, ERR_INSUFFICIENT_AGGREGATORS);
        assert!(num_aggregators == std::vector::length(&all_update_data), ERR_INSUFFICIENT_AGGREGATORS);

        let true_votes = 0;
        let now = timestamp::now_seconds();

        let i = 0;
        while (i < num_aggregators) {
            let aggregator_address = *std::vector::borrow(&aggregator_addresses, i);
            let update_data = *std::vector::borrow(&all_update_data, i);

            // 1. Update the aggregator
            update_action::run<AptosCoin>(account, update_data);

            // 2. Read and verify
            let aggregator_obj = object::address_to_object<Aggregator>(aggregator_address);
            let current_result = aggregator::current_result(aggregator_obj);
            let decimal_val = aggregator::result(&current_result);
            let timestamp_val = aggregator::timestamp(&current_result);
            
            assert!(now >= timestamp_val && now - timestamp_val <= max_staleness_seconds, ERR_STALE_DATA);
            
            let (value, _neg) = decimal::unpack(decimal_val);
            if (value > 0) {
                true_votes = true_votes + 1;
            };

            i = i + 1;
        };

        // 3. Determine consensus (Majority)
        // e.g. 2 out of 3, 3 out of 5, etc.
        let threshold = (num_aggregators / 2) + 1;
        let result = true_votes >= threshold;

        // Note: If true_votes is low, it might mean failure, but we need to check if false_votes >= threshold too
        // to be strictly "consensus". Otherwise it could be a tie or mixed data.
        let false_votes = num_aggregators - true_votes;
        assert!(true_votes >= threshold || false_votes >= threshold, ERR_NO_CONSENSUS);

        // 4. Update the autocrat proposal (Optimistic)
        autocrat::set_pending_resolution(proposal_address, result);
    }

    #[view]
    /// Returns the health status of an oracle: (is_healthy, last_update_age_seconds)
    public fun get_oracle_health(
        aggregator_address: address,
        tolerance_seconds: u64
    ): (bool, u64) {
        let aggregator_obj = object::address_to_object<Aggregator>(aggregator_address);
        let current_result = aggregator::current_result(aggregator_obj);
        let timestamp_val = aggregator::timestamp(&current_result);
        
        let now = timestamp::now_seconds();
        let age = if (now > timestamp_val) { now - timestamp_val } else { 0 };
        (age <= tolerance_seconds, age)
    }
}
