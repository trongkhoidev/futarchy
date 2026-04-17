module futarchy_addr::dispatcher {
    use std::vector;
    use aptos_framework::primary_fungible_store;
    use aptos_framework::object;
    use aptos_framework::fungible_asset::Metadata;
    use futarchy_addr::math_utils;

    /// Error codes
    const ERR_INVALID_PAYLOAD: u64 = 1;
    const ERR_UNKNOWN_ACTION: u64 = 2;

    /// Action Types
    const ACTION_TREASURY_TRANSFER: u8 = 1;
    const ACTION_UPDATE_CONFIG: u8 = 2;

    /// Dispatches an action based on the payload.
    /// Payload format for Treasury Transfer:
    /// [32 bytes: ignored/header] [1 byte: ACTION_TYPE=1] [32 bytes: recipient] [32 bytes: metadata_addr] [8 bytes: amount]
    public fun dispatch(resource_signer: &signer, payload: &vector<u8>) {
        let len = vector::length(payload);
        if (len < 33) return;

        let action_type = *vector::borrow(payload, 32);

        if (action_type == ACTION_TREASURY_TRANSFER) {
            if (len < 33 + 32 + 32 + 8) return;
            
            let recipient = math_utils::vector_to_address(vector::slice(payload, 33, 33 + 32));
            let metadata_addr = math_utils::vector_to_address(vector::slice(payload, 33 + 32, 33 + 32 + 32));
            let amount = math_utils::vector_to_u64(vector::slice(payload, 33 + 32 + 32, 33 + 32 + 32 + 8));
            
            let metadata = object::address_to_object<Metadata>(metadata_addr);
            primary_fungible_store::transfer(resource_signer, metadata, recipient, amount);
        } else if (action_type == ACTION_UPDATE_CONFIG) {
            // Payload format for Config Update:
            // [32 bytes: header] [1 byte: ACTION_TYPE=2] [1 byte: CONFIG_PARAM_BYTE] [variable: value]
            if (len < 34) return;
            let config_param = *vector::borrow(payload, 33);
            
            if (config_param == 1) { // Treasury Address
                if (len < 34 + 32) return;
                let addr = math_utils::vector_to_address(vector::slice(payload, 34, 34 + 32));
                futarchy_addr::config::set_treasury_address(addr);
            } else if (config_param == 2) { // Min Trading Window
                if (len < 34 + 8) return;
                let val = math_utils::vector_to_u64(vector::slice(payload, 34, 34 + 8));
                futarchy_addr::config::set_min_trading_window(val);
            } else if (config_param == 3) { // Min Signal Threshold
                if (len < 34 + 16) return;
                let val = math_utils::vector_to_u128(vector::slice(payload, 34, 34 + 16));
                futarchy_addr::config::set_min_signal_threshold(val);
            } else if (config_param == 4) { // Dispute Window
                if (len < 34 + 8) return;
                let val = math_utils::vector_to_u64(vector::slice(payload, 34, 34 + 8));
                futarchy_addr::config::set_dispute_window(val);
            } else if (config_param == 5) { // Arbitration Panel
                if (len < 35) return;
                let num_addr = (*vector::borrow(payload, 34) as u128);
                if (len < 35 + (num_addr as u64) * 32) return;
                let panel = vector::empty<address>();
                let i = 0;
                while ((i as u128) < num_addr) {
                    let start = 35 + (i * 32);
                    let addr = math_utils::vector_to_address(vector::slice(payload, start, start + 32));
                    vector::push_back(&mut panel, addr);
                    i = i + 1;
                };
                futarchy_addr::config::set_arbitration_panel(panel);
            };
        };
    }
}
