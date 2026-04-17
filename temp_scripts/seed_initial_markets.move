script {
    use std::string;
    use std::signer;
    use std::vector;
    use futarchy_addr::autocrat;
    use futarchy_addr::faucet;

    fun main(admin: &signer) {
        let admin_addr = signer::address_of(admin);
        
        // 1. Initialize Faucet if not already initialized
        faucet::init_faucet(admin);
        
        // 2. Claim some mUSDC for the admin to seed the markets
        faucet::claim(admin);
        faucet::claim(admin); // Get 2,000 mUSDC Total
        
        let collateral_meta = faucet::get_collateral_metadata();
        let initial_liquidity = 500 * 1000000; // 500 mUSDC per market
        let window_seconds = 7 * 24 * 60 * 60; // 7 days
        
        // Market 1: Sports
        autocrat::submit_proposal(
            admin,
            string::utf8(b"Lakers win April 15"),
            string::utf8(b"Switchboard Job: API-Sports Lakers vs Celtics Score"),
            collateral_meta,
            window_seconds,
            initial_liquidity,
            vector::empty<u8>(),
            @0x123 // Mock Oracle Address
        );
        
        // Market 2: News
        autocrat::submit_proposal(
            admin,
            string::utf8(b"SB V3 Launch by May 1"),
            string::utf8(b"Switchboard Job: GNews 'Switchboard V3' verification"),
            collateral_meta,
            window_seconds,
            initial_liquidity,
            vector::empty<u8>(),
            @0x456 // Mock Oracle Address
        );
    }
}
