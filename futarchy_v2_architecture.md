# Futarchy Protocol V2: Technical Architecture

This document serves as the Source of Truth for the Futarchy Protocol V2 architecture on Aptos. The protocol has been streamlined to a **USDC-only collateral model**, removing external yield integrations to maximize performance, precision, and security.

---

## 1. High-Level Project Architecture

The protocol is composed of five specialized Move modules. The architecture enforces a strict separation of concerns, ensuring isolated security parameters for asset custody, market trading, and governance logic.

### Module Breakdown

*   **`autocrat.move` (The Orchestrator)**: The brain of the protocol. It manages the entire lifecycle of a proposal—from submission and TWAP updates through to optimistic dispute resolution and final payload execution.
*   **`vault.move` (The Custodian)**: The atomic asset layer. It custodies the USDC collateral, issues the conditional token sets (PASS YES/NO, FAIL YES/NO), and manages the strict 1:1 redemption math.
*   **`market.move` (The Exchange)**: The AMM engine. It implements the Gaussian mathematical invariant for trading conditional tokens and calculates the dynamic volatility fees.
*   **`oracle_adapter.move` (The Bridge)**: The external data interface. It bridges the protocol to Switchboard (or DIVE) to optimistically fetch the True/False outcome of the real-world success metric.
*   **`config.move` (The Registry)**: The global state layer. It holds protocol-wide parameters such as the minimum trading window, the treasury address, and the recognized USDC metadata object.

### Data Flow Overview

```mermaid
graph TD
    User([User]) -->|Submit Proposal| Autocrat
    Autocrat -->|Initialize| Config
    Autocrat -->|Create Tokens/Lock Collateral| Vault
    Autocrat -->|Create Pairs| Market
    User -->|Trade Tokens| Market
    Market -->|Update Prices| Autocrat
    Oracle[Switchboard Oracle] -->|Resolve Metric| OracleAdapter
    OracleAdapter -->|Trigger Resolution| Autocrat
    Autocrat -->|Finalize Outcome| Vault
    User -->|Redeem| Vault
```

---

## 2. Detailed Proposal Lifecycle & Processing Logic

### Phase 1: Submission & Initialization
When `submit_proposal` is called in `autocrat.move` by a market creator:
1.  **Listing Fee & Configuration**: A 10 mUSDC listing fee is routed to the treasury (if the sender is not the protocol admin). The protocol verifies that the requested trading window and liquidity parameters ($\sigma$) meet baseline safety constants.
2.  **Vault Atomic Minting**: The Autocrat invokes `vault::initialize_vault`, which creates a unified `ConditionalVault` resource located at the proposal's address.
3.  **Token Generation**: The vault mints two sets of 6-decimal Fungible Assets conditionally backing the proposal:
    *   **PASS Set**: PASS YES / PASS NO
    *   **FAIL Set**: FAIL YES / FAIL NO
4.  **Market Seeding**: Two separate `LiquidityPool` objects are created via `market::create_pool`—one for the PASS market and one for the FAIL market. The creator's initial USDC collateral deposits an equal supply of YES/NO tokens into both AMM pools to establish the starting liquidity.

### Phase 2: Trading & AMM Logic
Traders interact with the PASS and FAIL pools to express their bets on the proposal's enactment and its real-world success.
1.  **Gaussian Invariant**: `market::swap` computes the exchange rate of YES vs. NO tokens based on a Normal Distribution PDF structure defined as $K = \Phi^{-1}(1 - X/L) + \Phi^{-1}(1 - Y/L)$. This concentrates liquidity around the probability curve, rather than the standard constant product formula.
2.  **Dynamic Fee Calculation**: Instead of a static swap fee, `calculate_volatility_fee` monitors price velocity ($\Delta Price / \Delta Time$). In periods of high volatility, the fee dynamically scales from a base of **0.3% up to 5.0%**. This suppresses malicious manipulation and compensates LPs for impermanent loss vectors on volatile event responses.

### Phase 3: Enactment Finalization (The TWAP Stage)
When the active trading window expires, `autocrat::finalize_proposal` calculates whether the protocol should enact the proposal payload:
1.  **Minimum Signal Check**: The total trading volume generated across both markets is validated against the `min_signal_threshold`. If sufficient volume wasn't generated, the proposal is rejected citing low confidence.
2.  **TWAP Comparison**: The Time-Weighted Average Price (TWAP) of the YES token in the PASS market is compared against the YES token in the FAIL market.
3.  **Premium Mathematics**: To mitigate risk, a pass premium is enforced: $TWAP_{PASS} * 10000 > TWAP_{FAIL} * (10000 + Premium\_BPS)$.
4.  **State Transition**: If conditions are met, the autocrat state shifts to `STATUS_RESOLVED` and the `vault` sets its internal `winning_outcome` to `1` (PASS). Otherwise, it sets it to `2` (FAIL/REJECTED).

### Phase 4: Resolution & Oracle Integration (The Settlement)
Once enacted, the real-world metric must happen and be verified.
1.  **Optimistic Push**: Any user invokes `oracle_adapter::resolve_with_switchboard`. The adapter pulls the True/False state from the predefined Switchboard aggregator.
2.  **Challenge Window**: Autocrat sets the proposal to `STATUS_PENDING_DISPUTE`, opening a **24-hour Optimistic Challenge Window**.
3.  **Finalization**: If no challenge is raised within 24 hours (or if the challenge is dismissed by the `arbitration_panel`), `finalize_resolution` permanently resolves the event true/false state inside the `vault`.

### Phase 5: Redemption & Execution
1.  **Annulment Refunds (`redeem_annulled_tokens`)**: The branch that did *not* win the enactment vote (e.g., the FAIL tokens if the proposal PASSed) is structurally void. The Vault unlocks precisely **1 USDC** for every 1 YES and 1 NO token burned simultaneously from the annulled branch, granting 100% principal protection based on standard collateral lockup math.
2.  **Winning Payouts (`redeem_winning_token`)**: For the branch that *did* win enactment, traders only receive a USDC payout if they hold the single token corresponding to the final oracle metric result (YES if True, NO if False). 
3.  **Auto-Execution`: Assuming the proposal PASSED and the oracle finalized favorably, the 32-byte `execution_payload` target is verified against `manager::is_whitelisted`. Once approved, `autocrat::execute_payload` securely fires the byte array through the decentralized `executor`.

---

## 3. Financial Safety & Constraints

### The Vault Invariant
The protocol’s core economic security relies on a strictly conserved token invariant for 6-decimal USDC:
$$\text{1 USDC} \iff \text{1 YES Token} + \text{1 NO Token}$$
Because the protocol was refactored to remove external `stAPT` yield rebasing and arbitrary performance fees, the `total_collateral_locked` integer remains deterministically backed. The protocol operates fully solvent without risk of de-pegging external derivatives.

### Dispute Bonds & Slashing Mechanism
To challenge an optimistic oracle resolution, the challenger must lock a **Dispute Bond** into the vault in basic USDC.
The formula scales dynamically off market manipulation incentives:
$$Bond = \max(500\text{ USDC}, 1\% \text{ of Total Value Locked (TVL)})$$
*   **If Upheld** (Oracle was manipulated/wrong): The autocrat sets the outcome to `STATUS_ABORTED` and refunds the challenger's bond via `vault::release_dispute_bond`.
*   **If Rejected** (Oracle was correct): The autocrat finalizes the proposal normally and routes the challenger's bond to the DAO Treasury via `vault::slash_dispute_bond` as punishment for spam.

---

## 4. Code Map & Storage Locations

| Concept / Struct | Module | Storage Location | Description |
| :--- | :--- | :--- | :--- |
| **`GovernanceConfig`** | `config.move` | Global `@futarchy_addr` | Holds global constants: listing fee, windows, USDC metadata, and arbitration panel list. |
| **`Proposal`** | `autocrat.move` | Proposal Named Object Address | The core state machine object. Tracks execution payloads, twap arrays, and lifecycle enums. Generated via `object::create_named_object(creator, seed_bytes)`. |
| **`ConditionalVault`** | `vault.move` | Proposal Named Object Address | Shares the Object ID with the `Proposal`. Secures the USDC and references real-time metric results. |
| **`LiquidityPool`** | `market.move` | Sticky Pool Object Address | The dedicated instance of an AMM. Each proposal spins up exactly two Pool objects (Pass & Fail) owning their own reserves, cumulative volume, and $K$ curve states. |
