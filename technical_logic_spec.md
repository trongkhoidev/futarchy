# Futarchy Protocol V2: Technical Logic & Operational Specification

**Version:** 2.1.0 (USDC-Only & DIVE-Integrated)  
**Status:** Production Ready  
**Network:** Aptos Mainnet/Testnet Compatible

---

## 1. Module Responsibilities & System Flow

The Futarchy Protocol V2 architecture is decentralized across five core Move modules. The system manages the entire lifecycle of a prediction-market-driven governance proposal.

### Module Map:
*   **`autocrat.move`**: The Central Orchestrator. Manages proposal state, TWAP accumulation, veto logic, and execution of successful payloads.
*   **`vault.move`**: The Asset Custodian. Handles the atomic minting of conditional tokens and ensures the $1:4$ collateral invariant.
*   **`market.move`**: The Liquidity Engine. Implements the Gaussian AMM invariant, dynamic volatility fees, and price price discovery.
*   **`oracle_adapter.move`**: The Intelligence Interface. A "Push-model" adapter for DIVE AI Swarms to submit external truth values.
*   **`config.move`**: The Parameter Store. Holds protocol-wide constants such as the DIVE reporter whitelist and treasury addresses.

### Step-by-Step Flow:
1.  **`submit_proposal`**: Creator pays a 10 mUSDC listing fee. The module initializes a Resource Account, creates a `ConditionalVault`, and deploys two `LiquidityPools` (PASS vs FAIL).
2.  **`TRADING`**: The proposal enters a fixed window (default 7 days). Users mint conditional tokens and trade in secondary markets.
3.  **`finalize_proposal`**: Once the window closes, `autocrat` compares the accumulated TWAPs. If `TWAP_PASS > TWAP_FAIL * (1 + Premium_BPS)`, the proposal is **RESOLVED** as Winner: PASS.
4.  **`DIVE_RESOLUTION`**: The whitelisted DIVE AI swarm researches the success metric off-chain and pushes a result via `resolve_with_dive`. This enters the **24-hour Optimistic Window**.
5.  **`DISPUTE_WINDOW`**: Anyone can challenge the AI's result by posting a **Dispute Bond**. If challenged, the **Arbitration Panel** (Admins/DAO) decides the outcome.
6.  **`FINALIZED`**: After 24h (no challenge) or Arbitration, the proposal is finalized.
7.  **`REDEMPTION`**: The "Winner" tokens (e.g., Pass-YES) become redeemable for 1 USDC. Annulled tokens are refunded (minus 0.5%).

---

## 2. Core Processing Logic (Phase-by-Phase)

### A. Atomic Minting (The Invariant)
In `vault.move`, the protocol enforces a strict mathematical invariant to ensure solvency:
**$1 \text{ USDC} \rightleftharpoons 1 \text{ Pass-YES} + 1 \text{ Pass-NO} + 1 \text{ Fail-YES} + 1 \text{ Fail-NO}$**

*   **Logic**: Users deposit $X$ USDC. The vault mints $X$ tokens of *each* of the 4 types.
*   **Solvency**: Because only *one* of these four tokens can ever be "The Winner" (e.g., Pass AND result was YES), the vault is always 100% collateralized to pay out the winner while refunding the annulled branches.

### B. Gaussian AMM & Dynamic Fees
The AMM does NOT use $x \cdot y = k$. Instead, it uses the **Gaussian Invariant**:
**$\Phi^{-1}(1 - x/L) + \Phi^{-1}(1 - y/L) = k$**

*   **Liquidity Concentration**: This invariant concentrates liquidity near the 0.5 price point (market equilibrium), allowing huge volume for governance decisions with low slippage.
*   **Dynamic Volatility Fee**: Logic in `market.move` calculates:
    $$Fee = BaseFee + \frac{\Delta Price}{\Delta Time} \cdot Multiplier$$
    The fee dynamically scales between **0.3% and 5%** to penalize high-frequency manipulation (toxic flow).

### C. TWAP Enactment Math
The `autocrat` module accumulates price data every block:
$$TWAP_{cumulative} = \sum (Price \cdot \Delta Time)$$
Upon finalization, the check is:
$$TWAP_{pass} > TWAP_{fail} \cdot (1 + \frac{Premium\_BPS}{10000})$$
This ensures a "Decision" is only made if the market signals a clear positive impact.

---

## 3. Exception Handling & Edge Cases

### I. Annulment Handling
When a proposal is RESOLVED (e.g., outcome = PASS), the **FAIL branch** is instantly annulled.
*   **FAIL Branch**: {Fail-YES, Fail-NO} both lose their outcome value but retain their **Collateral Value**.
*   **Refund**: Users can redeem the {Fail-YES + Fail-NO} pair for 1 USDC (minus a 0.5% fee to the treasury). This protects traders from losing principal on a branch that never happened.

### II. Dispute & Slashing logic
*   **Dispute Bond**: Calculated as $max(500, 1\% \text{ TVL})$.
*   **Challenger Success**: If the Arbitration Panel upholds the dispute, the challenger gets their bond back, and the proposal is **ABORTED**.
*   **Challenger Failure**: If the DIVE result is upheld, the challenger's bond is **Slashed** to the Treasury.

### III. Aborted States
If a proposal is ABORTED (due to veto or successful dispute):
*   Both PASS and FAIL branches become annulled.
*   All users can redeem their token pairs for 100% of their USDC principal.
*   Market liquidity providers can remove liquidity at the current exit price.

---

## 4. Mathematical Invariants

1.  **The Vault Solvency Invariant**:
    $$\text{Total USDC In Vault} \geq \max(\text{Total Redemptions Possible})$$
    The atomic minting process ensures that for any resolution state $\{Pass/Fail, Yes/No\}$, exactly 1 USDC is required to satisfy 1 token of the winning type.
2.  **Constant Sum of Probits**:
    For a transaction $\Delta x$ resulting in $\Delta y$, the following must hold:
    $$inv\_cdf(1 - \frac{x + \Delta x}{L}) + inv\_cdf(1 - \frac{y - \Delta y}{L}) \approx k$$

---

## 5. Error Code Map

| Code | Label | Reason/Trigger |
| :--- | :--- | :--- |
| **1** | `ERR_NOT_AUTHORIZED` | Caller is not Admin or Whitelisted DIVE Reporter. |
| **2** | `ERR_PROPOSAL_NOT_FOUND` | Invalid proposal address provided. |
| **101** | `ERR_VAULT_RESOLVED` | Attempted to mint/burn tokens in a resolved vault. |
| **105** | `ERR_INVALID_STATUS` | Calling an action (e.g., execute) in the wrong state. |
| **106** | `ERR_INSUFFICIENT_SIGNAL` | Volume threshold (1000 USDC) not met at end of window. |
| **107** | `ERR_WINDOW_TOO_SHORT` | Proposed trading window is below the 1-hour minimum. |
| **108** | `ERR_WINDOW_EXPIRED` | Attempting to challenge after the 24h window closed. |
| **201** | `ERR_SIGMA_TOO_LOW` | Gaussian Sigma is too low, causing high price sensitivity. |

---

## 6. Cross-Chain Verification (DIVE: Hedera to Aptos)

DIVE natively operates on the **Hedera Hashgraph** to take advantage of its low-latency consensus for AI swarms. To integrate with Aptos, the protocol uses a **Federated Relayer Architecture**:

1.  **Swarm Consensus (Hedera)**: The DIVE Swarm researches the proposal and reaches the final T/F consensus on the Hedera network.
2.  **Relay Event**: A whitelisted Relayer (monitoring Hedera via mirror nodes) captures the consensus payload and research URI.
3.  **Reporter Submission (Aptos)**: The Relayer sign-and-submits the `resolve_with_dive` transaction to the `oracle_adapter` on Aptos.
4.  **Verification**: The `oracle_adapter` asserts that the sender matches the `dive_reporter_address` stored in the global config.
5.  **Optimistic Settlement**: Once submitted, the 24-hour challenge window opens on Aptos. This allows anyone to verify the research URI (stored on IPFS/Arweave) and challenge the result if the Relayer or Swarm was malicious.

---

## 7. Operational Flow Summary

| Phase | Duration | Status | Key Trigger |
| :--- | :--- | :--- | :--- |
| **Submission** | Instant | `TRADING` | `submit_proposal()` |
| **Trading** | 7 Days (Config) | `TRADING` | Market Swaps |
| **Enactment** | Instant | `RESOLVED` | `finalize_proposal()` |
| **Verification** | Off-chain | `PENDING_DISPUTE` | `resolve_with_dive()` |
| **Challenge** | 24 Hours | `DISPUTED` (Opt) | `challenge_resolution()` |
| **Finalization** | Instant | `FINALIZED` | `finalize_resolution()` |
| **Settlement** | Permanent | `FINALIZED` | `redeem_winning_token()` |
