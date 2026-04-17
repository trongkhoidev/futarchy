---
phase: planning
title: "Planning: Futarchy Protocol Enhancements (V2)"
description: "Task breakdown, milestones, dependencies, and estimates for dispute resolution, automated execution, yield collateral, dynamic fees, veto, router, and UX improvements."
feature: protocol-enhancements
depends-on: futarchy-protocol
status: draft
---

# Project Planning & Task Breakdown

## Milestones
**What are the major checkpoints?**

- [x] **Milestone 8: Optimistic Dispute Mechanism** — Challenge window, bond escrow, and multi-sig arbitration fully functional.
- [x] **Milestone 9: Automated Execution** — Execution payloads trigger real on-chain actions via Resource Account upon PASS finalization.
- [x] **Milestone 10: Economic Engine** — Dynamic fees and yield-bearing collateral (stAPT) operational.
- [x] **Milestone 11: Growth & UX** — Permissionless markets, veto delegation, atomic router, and keyless onboarding integrated.

## Task Breakdown
**What specific work needs to be done?**

### Phase 1: Safety Layer — Dispute & Execution (High Priority)

#### 1.1 Optimistic Dispute Mechanism
- [x] Task 1.1.1: Add `STATUS_PENDING_DISPUTE`, `STATUS_DISPUTED`, `STATUS_FINALIZED` constants and fields to `Proposal`
- [x] Task 1.1.2: Add `dispute_window_seconds`, `arbitration_panel` to `GlobalConfig`
- [x] Task 1.1.3: Centralize `max(500 USDC, 1% of Market TVL)` calculation
- [x] Task 1.1.4: Refactor `oracle_adapter` to set `STATUS_PENDING_DISPUTE`
- [x] Task 1.1.5: Implement `finalize_after_window`
- [x] Task 1.1.6: Implement bond escrow in `vault.move`
- [x] Task 1.1.7: Implement `challenge_resolution`
- [x] Task 1.1.8: Implement `arbitrate_dispute` (Nullify & Refund)
- [x] Task 1.1.9: Add auto-finalization fallback (72h deadlock timer)
- [x] Task 1.1.10: Move Prover specs for bond custody, challenge window invariants
- [x] Task 1.1.11: Unit tests for v2 safety flow

#### 1.2 Automated Execution Payload
- [x] Task 1.2.1: Expose `manager::get_signer` to `autocrat`
- [x] Task 1.2.2: Add `execution_payload` to `Proposal`
- [x] Task 1.2.3: Implement `autocrat::execute_payload` with whitelist dispatch
- [x] Task 1.2.4: Implement `Registry` in `manager.move` with default whitelists
- [x] Task 1.2.5: Handle execution failure gracefully
- [x] Task 1.2.6: Unit tests for execution security

---

### Phase 2: Economic Engine (Medium Priority)

#### 2.1 Dynamic Volatility-Based Fees
- [x] Task 2.1.1: Add volatility fields to `LiquidityPool`
- [x] Task 2.1.2: Implement `calculate_volatility_fee` (price velocity)
- [x] Task 2.1.3: Integrate `calculate_volatility_fee` into `swap`
- [x] Task 2.1.4: Add `update_pool_parameters` admin entries
- [x] Task 2.1.5: Unit tests for fee sensitivity

#### 2.2 Yield-Bearing Collateral (stAPT)
- [x] Task 2.2.1: Add yield fields to `ConditionalVault` (Done in `vault.move`)
- [x] Task 2.2.2: Implement performance fee deduction (10%) (Done in `update_exchange_rate`)
- [x] Task 2.2.3: Implement `vault::set_yield_parameters` (Done in `vault.move`)
- [x] Task 2.2.4: Integrate exchange rate tracking in redemptions (Done in `redeem_winning_token`)
- [x] Task 2.2.5: Handle stAPT depeg (conservative redemptions) (Done with initial rate floor)
- [x] Task 2.2.6: Unit tests for yield accrual (Done in `v2_yield_tests.move`)

---

### Phase 3: Growth & UX (Low Priority)

#### 3.1 Veto Delegation
- [x] Task 3.1.1: Create `governance.move` with `VetoRegistry` and `VetoDelegation` structs
- [x] Task 3.1.2: Implement `delegate_veto`, `revoke_delegation`, `exercise_veto` entry functions
- [x] Task 3.1.3: Add `veto_kill_threshold_bps` to `GlobalConfig`
- [x] Task 3.1.4: Hook veto check into `autocrat::finalize_proposal` — kill if threshold exceeded
- [x] Task 3.1.5: Unit tests: delegation, revocation, threshold kill, expiry

#### 3.2 Permissionless Market Creation
- [x] Task 3.2.1: Add `listing_fee` to `GlobalConfig`
- [x] Task 3.2.2: Remove admin-only restriction from `submit_proposal` (keep admin override for fee waiver)
- [x] Task 3.2.3: Collect listing fee in `submit_proposal` and transfer to treasury
- [x] Task 3.2.4: Unit tests: permissionless creation, fee collection, fee waiver by admin

#### 3.3 Atomic Router
- [x] Task 3.3.1: Create `router.move` with `friend` declarations for `vault` and `market`
- [x] Task 3.3.2: Implement `mint_and_sell_no` — atomic mint + swap in one transaction
- [x] Task 3.3.3: Implement `mint_and_sell_yes` — atomic mint + swap in one transaction
- [x] Task 3.3.4: Unit tests: atomic execution, slippage protection, gas profiling

#### 3.4 Keyless Onboarding (Frontend Only)
- [x] Task 3.4.1: Integrate `@aptos-labs/wallet-adapter-react` with AIP-61 Keyless configuration in `AptosContext.jsx`
- [x] Task 3.4.2: Add "Sign in with Google" button component to `App.jsx`
- [x] Task 3.4.3: Implementation guide for Ephemeral Key Pair generation (See `docs/ai/implementation/keyless-onboarding.md`)
- [x] Task 3.4.4: Walkthrough for account recovery and transaction signing

#### Phase 4: Risk Mitigations & Formalization (Newly Discovered)
- [x] Task 4.1.1: Refactor `autocrat::calculate_dispute_bond` with tiered logic (10% TVL for < 5000 USDC, $max(500, 1% TVL)$ for large markets).
- [x] Task 4.1.2: Reconfigure `market::LiquidityPool` dynamic fees: Base 0.05% (5 bps) to Max 1.5% (150 bps).
- [x] Task 4.1.3: Update `vault::redeem_annulled_tokens` to levy a 0.5% - 1.0% annulment fee to eliminate risk-free yield parking on FAIL branches.
- [x] Task 4.1.4: Provide exact production-grade formalizations (Added Move Prover specs to `vault`, `market`, and `autocrat`).

---

## Dependencies
**What needs to happen in what order?**

```mermaid
graph LR
    A[1.1 Dispute Mechanism] --> B[1.2 Execution Payload]
    A --> C[2.2 Yield Collateral]
    B --> D[3.2 Permissionless Markets]
    
    E[2.1 Dynamic Fees] --> F[Phase 2 Complete]
    C --> F
    
    G[3.1 Veto Delegation] --> H[Phase 3 Complete]
    D --> H
    I[3.3 Atomic Router] --> H
    J[3.4 Keyless Onboarding] --> H
    
    A --> K[Existing Protocol - All Complete ✅]
```

### Key Dependencies
- **Dispute mechanism must be complete before Execution**: Execution should only trigger after dispute window has closed
- **Dispute mechanism must be complete before Yield Collateral**: Bond escrow reuses vault patterns
- **Execution must exist before Permissionless Markets**: Permissionless proposal creation needs the safety of automated execution
- **Dynamic Fees and Yield Collateral are independent**: Can be developed in parallel
- **All Phase 3 tasks are independent**: Can be parallelized

### External Dependencies
- **Amnis Finance stAPT**: Must verify testnet availability; fallback to mock
- **Aptos AIP-61 SDK**: Keyless account support in wallet adapter
- **Switchboard SDK compatibility**: No breaking changes expected since we already integrate

---

## Timeline & Estimates
**When will things be done?**

| Phase | Duration | Effort | Target |
| :--- | :--- | :--- | :--- |
| Phase 1: Safety Layer (Dispute + Execution) | 2 weeks | ~80 hours | Week 13 |
| Phase 2: Economic Engine (Fees + Yield) | 1.5 weeks | ~50 hours | Week 15 |
| Phase 3: Growth & UX (Veto + Router + Keyless) | 2 weeks | ~70 hours | Week 17 |
| **Total** | **~5.5 weeks** | **~200 hours** | |

**Buffer**: +1.5 weeks for unknowns (stAPT integration, AIP-61 SDK stability, execution security review).

---

## Risks & Mitigation
**What could go wrong?**

| Risk | Severity | Likelihood | Mitigation |
| :--- | :--- | :--- | :--- |
| Execution payload introduces privilege escalation vulnerability | **Critical** | Medium | Restrict to Resource Account capabilities; whitelist callable modules; formal verification with Move Prover |
| stAPT not available on testnet | Medium | Medium | Create mock stAPT in `faucet.move`; design vault logic to work with any FA-compliant yield token |
| Dispute mechanism adds too much latency for sports markets | Medium | Low | Make `dispute_window_seconds` configurable per proposal; sports markets can use shorter windows |
| AIP-61 Keyless SDK has breaking changes or limited testnet support | Low | Medium | Implement as opt-in; standard wallet connection remains primary flow |
| Dynamic fee calculation introduces rounding errors in fixed-point math | Medium | Medium | Extensive unit tests with edge cases; use existing `math_utils.move` for consistent precision |
| Veto delegation creates governance deadlock | Medium | Low | Delegations expire; add cooldown between veto exercises; admin override remains |

---

## Resources Needed
**What do we need to succeed?**

### Additional Tools & Services (beyond V1)
- Amnis Finance stAPT contract address (testnet)
- Aptos AIP-61 Keyless documentation and SDK
- Multi-sig wallet tooling for arbitration panel (could use Aptos MultiSig or Gnosis-style)

### Knowledge Gaps to Address
- AIP-11 generic transaction dispatch security model
- stAPT exchange rate oracle/calculation method
- Aptos Paymaster/fee sponsorship API (AIP-68 or custom)
