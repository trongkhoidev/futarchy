module futarchy_addr::router {
    use futarchy_addr::vault;
    use futarchy_addr::market;
    use futarchy_addr::autocrat;

    /// Error codes
    const ERR_INVALID_PROPOSAL: u64 = 1;

    /// Mint PASS tokens (YES+NO) and immediately sell NO for YES.
    /// Result: User holds only YES tokens (Double long PASS).
    public entry fun mint_and_sell_no(
        account: &signer,
        proposal_address: address,
        amount: u64,
        min_amount_out: u64
    ) {
        let pass_market = autocrat::get_pass_market_addr(proposal_address);
        
        // 1. Mint YES + NO from collateral
        vault::mint_pass_tokens(account, proposal_address, amount);
        
        // 2. Sell NO to get YES
        // In market::swap, is_buy_yes = true means In=NO, Out=YES
        market::swap(account, pass_market, true, amount, min_amount_out);
    }

    /// Mint PASS tokens (YES+NO) and immediately sell YES for NO.
    /// Result: User holds only NO tokens.
    public entry fun mint_and_sell_yes(
        account: &signer,
        proposal_address: address,
        amount: u64,
        min_amount_out: u64
    ) {
        let pass_market = autocrat::get_pass_market_addr(proposal_address);
        
        // 1. Mint YES + NO from collateral
        vault::mint_pass_tokens(account, proposal_address, amount);
        
        // 2. Sell YES to get NO
        // In market::swap, is_buy_yes = false means In=YES, Out=NO
        market::swap(account, pass_market, false, amount, min_amount_out);
    }

    /// Same for FAIL market (Shorting/Longing the FAIL outcome)
    public entry fun mint_fail_and_sell_no(
        account: &signer,
        proposal_address: address,
        amount: u64,
        min_amount_out: u64
    ) {
        let fail_market = autocrat::get_fail_market_addr(proposal_address);
        vault::mint_fail_tokens(account, proposal_address, amount);
        market::swap(account, fail_market, true, amount, min_amount_out);
    }

    public entry fun mint_fail_and_sell_yes(
        account: &signer,
        proposal_address: address,
        amount: u64,
        min_amount_out: u64
    ) {
        let fail_market = autocrat::get_fail_market_addr(proposal_address);
        vault::mint_fail_tokens(account, proposal_address, amount);
        market::swap(account, fail_market, false, amount, min_amount_out);
    }
}
