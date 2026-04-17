---
phase: requirements
title: "Requirements: Futarchy Protocol Enhancements (V2)"
description: "Supplemental requirements for governance safety, economic efficiency, market growth, and UX improvements on the existing Futarchy Protocol."
feature: protocol-enhancements
depends-on: futarchy-protocol
status: draft
---

# Requirements & Problem Understanding

## Problem Statement
**What problem are we solving?**

The Futarchy Protocol V1 is deployed and functional on Aptos Devnet with a complete lifecycle: `autocrat → vault → market → oracle_adapter`. However, it currently lacks several safety, efficiency, and growth features needed for mainnet readiness and competitive differentiation against MetaDAO (Solana).

### Gap Analysis (Current State → Desired State)

| Area | Current State | Gap |
| :--- | :--- | :--- |
| **Dispute Resolution** | Oracle resolution is immediate and final (`oracle_adapter::resolve_with_switchboard` directly calls `autocrat::resolve_proposal_metric`) | No challenge window; a single bad oracle push permanently settles a market |
| **Automated Execution** | `Proposal.execution_payload` is stored as `vector<u8>` but never executed; resolution only flips vault state | Payloads are inert — "PASS" does not trigger any on-chain action |
| **Fee Model** | `market.move` uses a flat `fee_rate_bps = 30` (0.3%) with static `protocol_fee_share = 1000` (10%) | No volatility adjustment; LPs are exposed to toxic flow during high-volatility events |
| **Collateral Diversity** | Only `mUSDC` (mock faucet token) is supported as collateral | No liquid staking integration; users miss yield while capital is locked |
| **Market Creation** | Only the deployer account (`@futarchy_addr`) effectively creates proposals via `autocrat::submit_proposal` | No permissionless listing; no listing fee to gate spam |
| **Proposal Cancellation** | `cancel_proposal` exists (creator/admin only) | No community-driven veto or delegated security mechanism |
| **Onboarding** | Standard Petra/Martian wallet connection required | No social login or gas sponsorship for new users |
| **Batch Trading** | Users must separately mint tokens, then swap, in multiple transactions | High UX friction; unnecessary slippage from separate steps |

### Who is affected?

- **Market participants** — exposed to finality risk from oracle failures without dispute recourse
- **Liquidity providers** — earning sub-optimal fees during volatile periods, losing to toxic flow
- **Potential users** — deterred by wallet setup and multi-step trading complexity
- **Protocol treasury** — no automated execution of governance decisions; no listing fees

---

## Goals & Objectives
**What do we want to achieve?**

### Primary Goals (High Priority)

1. **Optimistic Dispute Mechanism (ODM)** — Add a time-locked challenge window between oracle resolution and finalization, with a bonding/slashing mechanism for dispute integrity.
2. **Automated Execution Payload** — Enable `execution_payload` in the `Proposal` struct to trigger real on-chain actions (entry function calls) upon PASS resolution, using the existing `manager.move` Resource Account.

### Secondary Goals (Medium Priority)

3. **Yield-Bearing Collateral** — Extend `vault.move` to accept **stAPT** (Amnis Finance) as collateral, with internal tracking of accrued staking yield so users earn ~7% APR while participating.
4. **Veto Delegation Logic** — Allow governance token holders to delegate veto power to trusted entities (security auditors, DAOs) with a kill threshold.

### Tertiary Goals (Low Priority)

5. **Dynamic Volatility-Based Fees** — Replace the flat `fee_rate_bps` in `market.move` with a responsive model that scales with the rate of price change in the Gaussian AMM.
6. **Permissionless Market Creation** — Allow any address to create markets by paying a listing fee (e.g., 10 APT), gated by an admin-configurable minimum.
7. **Account Abstraction & Keyless Onboarding** — Integrate Aptos OIDC (AIP-61) for social login and implement a Paymaster service for gasless first trades.
8. **Atomic Batch Trading (Router)** — Single-transaction entry point to mint conditional tokens and immediately sell one side, reducing UX friction and slippage.

### Non-Goals (Explicitly Out of Scope for V2)

- Cross-chain bridge integrations
- Multi-outcome markets (remain binary YES/NO only)
- Native mobile application
- DAO treasury management UI
- Token launch or IDO features
- Mainnet deployment (target is hardened Devnet/Testnet)

---

## User Stories & Use Cases
**How will users interact with the solution?**

### Dispute Participant
- As a **market participant**, I want to challenge a suspicious oracle result within a 24-hour window so that I can prevent a manipulated or erroneous resolution from becoming final.
- As a **disputer**, I want to stake a USDC bond when challenging a result so that only serious disputes are filed; if my dispute is upheld, I get my bond back.
- As a **protocol admin/sage**, I want to arbitrate disputed resolutions via a multi-sig so that the protocol has a final circuit breaker against oracle failures.

### Governance Automator
- As a **proposal creator**, I want my `execution_payload` to automatically execute a pre-defined on-chain action when the proposal passes, so that governance decisions are self-enforcing.
- As a **developer**, I want the execution payload to support generic Move entry function calls (AIP-11 style) so that proposals can trigger treasury transfers, parameter updates, or DeFi interactions.

### Yield-Seeking Trader
- As a **trader**, I want to deposit stAPT as collateral and receive conditional tokens while still earning Aptos staking rewards (~7% APR), so that my capital is not idle while I participate in markets.
- As a **LP**, I want stAPT-collateralized markets to function identically to USDC markets from a trading perspective.

### Veto Delegator
- As a **governance token holder**, I want to delegate my veto power to a trusted security auditor or DAO, so that dangerous proposals can be killed even if I'm not actively monitoring.
- As a **delegated vetuer**, I want to trigger an immediate proposal kill if the aggregated delegated veto power exceeds 33% of total supply.

### New User
- As a **first-time user**, I want to sign in with my Google or Apple ID (via OIDC) so that I don't need to install a wallet extension before trying the platform.
- As a **new trader**, I want my first 5 trades to be gas-free (sponsored by the protocol treasury) so that I can try the platform risk-free.

### Power Trader
- As an **active trader**, I want to split $USDC → (YES + NO) and immediately sell the NO side in a single atomic transaction, so that I can quickly take a YES position with minimal slippage.
- As an **LP**, I want fees to automatically increase during volatile periods so that I'm compensated for the higher risk of adverse selection.

### Market Creator
- As a **community member**, I want to create a new prediction market by paying a listing fee, so that I don't need admin access to propose interesting events.

### Edge Cases
- **Dispute bond insufficient**: Must define minimum bond amounts relative to market liquidity.
- **Execution payload fails**: Must handle revert gracefully without corrupting proposal state.
- **stAPT depeg event**: Vault must handle the case where stAPT/APT ratio diverges significantly.
- **Veto threshold reached mid-trading**: Must immediately halt trading and allow clean position exit.
- **Paymaster treasury exhaustion**: System must degrade gracefully back to user-paid gas.

---

## Success Criteria
**How will we know when we're done?**

### Functional Criteria

#### High Priority
- [ ] Challenge window (24h) prevents immediate finalization after oracle resolution
- [ ] Valid disputes return bond; frivolous disputes are slashed to treasury
- [ ] Multi-sig arbitration panel can override oracle results
- [ ] `execution_payload` triggers actual on-chain entry function calls upon PASS
- [ ] Resource Account (`manager.move`) holds execution permissions

#### Medium Priority
- [ ] stAPT accepted as collateral in `vault.move` with yield tracking
- [ ] Yield accrues to the vault and is distributed proportionally on redemption
- [ ] Delegated veto can kill a proposal at 33% threshold

#### Low Priority
- [ ] Dynamic fee multiplier adjusts `fee_rate_bps` based on price velocity
- [ ] Any address can create markets with a configurable listing fee
- [ ] OIDC social login works with Aptos Keyless (AIP-61)
- [ ] Paymaster sponsors gas for first 5 trades per address
- [ ] Atomic mint-and-swap router reduces trading to one transaction

### Performance Benchmarks
- Dispute resolution adds at most 1 additional transaction beyond current flow
- Execution payload completes within a single Aptos transaction (gas < 10,000 units)
- Dynamic fee computation adds negligible overhead to swap (< 5% gas increase)
- stAPT yield tracking uses no more than 1 additional storage slot per vault

### Security Criteria
- Move Prover verifies dispute bond custody and release logic
- Execution payload cannot escalate privileges beyond the Resource Account's capabilities
- Veto delegation cannot be abused to permanently lock proposals (cooldown required)
- stAPT integration handles depeg risk without allowing under-collateralized redemption

---

## Constraints & Assumptions
**What limitations do we need to work within?**

### Technical Constraints
- **Blockchain**: Aptos (Move language, aptos-node-v1.20.1 framework)
- **Token Standard**: AIP-21 Fungible Asset standard (already used throughout)
- **Oracle**: Switchboard On-Demand (already integrated via `switchboard_adapter` dependency)
- **AMM**: Gaussian PM-AMM with fixed-point math (`math_utils.move`, `gaussian.move`)
- **Resource Account**: `manager.move` already creates a resource account with `SignerCapability`
- **Existing Module Structure**: Changes must be backward-compatible with `autocrat`, `vault`, `market`, `oracle_adapter`, `faucet`, `gaussian`, `math_utils`, `manager`

### Aptos-Specific Constraints
- **AIP-61 Keyless Accounts**: Must verify testnet availability and SDK support
- **AIP-11 Script Execution**: Generic transaction dispatch requires careful security review
- **Liquid Staking**: stAPT (Amnis) must be verified on testnet; fallback to mock stAPT if unavailable

### Business Constraints
- Devnet/Testnet only for V2; mainnet remains out of scope
- Free API tiers for oracle data (API-Sports, GNews) remain the constraint
- No governance token exists yet; veto mechanism may use simulated governance tokens initially

### Assumptions
- Amnis Finance stAPT is available on Aptos testnet with standard FA interfaces
- Aptos AIP-61 Keyless infrastructure is operational on testnet
- The existing `manager.move` Resource Account pattern can be extended for execution
- Current 0.3% fee rate (30 bps) is the baseline for dynamic fee calculations
- Multi-sig arbitration can initially use a simple admin multi-check (2-of-3)

---

## Resolved Decisions & Clarifications

### 1. Execution Payload Security: Strict Whitelist with Expansion
- **Strategy**: Implement a strict "Allowlist" to prevent arbitrary or malicious entry function calls.
- **Initial Scope**: Whitelist only `aptos_framework` (for treasury/account operations) and protocol-owned modules (`futarchy_addr::*`).
- **Expansion Mechanism**: Any addition to the whitelist must be a "System Proposal" with higher security parameters (e.g., longer resolution window or higher PASS threshold).
- **Module**: Handled by a `Registry` in `manager.move`.

### 2. Dispute Bond Asset: USDC (Fixed + Scaling)
- **Asset**: Strictly **mUSDC** (the protocol's primary collateral).
- **Formula**: `max(500 USDC, 1% of Market TVL)`.
- **Logic**: Prevents spam while scaling cost for high-stakes markets.

### 3. Yield-Bearing Collateral: 10% Performance Fee
- **Strategy**: Enable users to earn delta yield while the protocol takes a sustainability cut.
- **Formula**: 90% of yield (stAPT price delta) to the user; 10% to the protocol Treasury.
- **Implementation**: `vault.move` must snapshot the stAPT/APT exchange rate at minting and reconcile at redemption.

### 4. Arbitration Panel: Nullify & Refund
- **Power**: The panel can **only** nullify a disputed result and trigger a full refund.
- **Mechanism**: If a dispute is upheld, the proposal is marked as `ABORTED`. YES/NO tokens are burned, and collateral is returned.
- **Rationale**: Prevents "God-mode" multisig behavior while providing a safety circuit breaker.

---

---

## Module Impact Summary

| Feature | Primary Module | Supporting Modules | Priority |
| :--- | :--- | :--- | :--- |
| **Optimistic Dispute** | `oracle_adapter.move` (new dispute flow) | `autocrat.move` (new `STATUS_DISPUTED` state), `vault.move` (bond escrow) | **High** |
| **Automated Execution** | `autocrat.move` (payload dispatch) | `manager.move` (Resource Account signer) | **High** |
| **Yield-Bearing Collateral** | `vault.move` (stAPT accounting) | `faucet.move` (mock stAPT for testing) | **Medium** |
| **Veto Delegation** | `autocrat.move` (veto registry + threshold check) | New: `governance.move` (delegation tracking) | **Medium** |
| **Dynamic Fees** | `market.move` (fee multiplier in `swap`) | `gaussian.move` / `math_utils.move` (price velocity calc) | **Low** |
| **Permissionless Markets** | `autocrat.move` (remove admin gate, add listing fee) | `market.move` (pool creation) | **Low** |
| **Keyless Onboarding** | `frontend/` (wallet adapter + OIDC) | None on-chain | **Low** |
| **Atomic Batch Trading** | New: `router.move` (mint + swap entry point) | `vault.move`, `market.move` | **Low** |
