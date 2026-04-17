---
phase: testing
title: "Testing Strategy: Futarchy Protocol Enhancements (V2)"
description: "Test plan covering dispute mechanism, execution payload, dynamic fees, yield collateral, veto, and router."
feature: protocol-enhancements
depends-on: futarchy-protocol
status: draft
---

# Testing Strategy

## Test Coverage Goals
**What level of testing do we aim for?**

- **Unit test coverage**: 100% of new/changed Move functions
- **Integration test scope**: Full dispute lifecycle, execution + settlement, yield collateral lifecycle
- **Move Prover**: Formal verification of bond custody, execution permissions, collateral invariants
- **Frontend**: Manual testing for OIDC login and gas sponsorship flows

## Unit Tests
**What individual components need testing?**

### Dispute Mechanism (oracle_adapter + autocrat)
- [x] `test_propose_resolution_starts_window`: Oracle resolution sets `STATUS_PENDING_DISPUTE` and starts timer (covered in `v2_safety_tests.move`)
- [x] `test_finalize_after_window_no_dispute`: After 24h with no dispute, proposal finalizes normally (covered in `v2_safety_tests.move`)
- [ ] `test_finalize_before_window_fails`: Calling finalize before window expires aborts
- [x] `test_challenge_resolution_valid`: Valid dispute with bond accepted, status → `STATUS_DISPUTED` (covered in `v2_safety_tests.move`)
- [x] `test_challenge_without_bond_fails`: Challenge without sufficient bond aborts (Covered in `v2_hardening_tests.move`)
- [ ] `test_challenge_after_window_fails`: Challenge filed after window expires aborts
- [x] `test_arbitrate_upheld`: Arbitration panel upholds dispute → bond returned, outcome reversed (covered in `v2_safety_tests.move`)
- [x] `test_arbitrate_rejected`: Arbitration panel rejects dispute → bond slashed to treasury (covered in `v2_safety_tests.move`)
- [ ] `test_arbitrate_insufficient_quorum`: Fewer than threshold votes → no change
- [x] `test_auto_finalize_deadlock`: After 72h with no arbitration, auto-finalizes with original result (covered in `v2_safety_tests.move`)

### Execution Payload (autocrat + manager)
- [x] `test_execute_payload_pass`: PASS proposal triggers execution payload successfully (covered in `v2_enhancement_tests.move`)
- [ ] `test_execute_payload_fail_outcome`: FAIL/REJECTED outcome does not trigger execution
- [ ] `test_execute_payload_before_finalization`: Execution before finalization aborts
- [ ] `test_execute_payload_unauthorized`: Non-admin/non-creator cannot trigger execution
- [x] `test_execute_payload_failure_graceful`: Failed execution does not block token redemption (covered in `v2_enhancement_tests.move` via unauthorized target check)

### Dynamic Fees (market)
- [ ] `test_dynamic_fee_increases_on_volatility`: Fee rises when price changes rapidly
- [ ] `test_dynamic_fee_decreases_on_stability`: Fee falls back to base during stable periods
- [x] `test_dynamic_fee_respects_floor`: Fee never goes below `base_fee_rate_bps` (Covered in `v2_hardening_tests.move`)
- [x] `test_dynamic_fee_respects_ceiling`: Fee never exceeds `max_fee_rate_bps` (Covered in `v2_hardening_tests.move`)
- [ ] `test_set_fee_bounds`: Admin can update fee boundaries

### Yield-Bearing Collateral (vault)
- [x] `test_yield_vault_creation`: Yield vault stores initial exchange rate correctly (covered in `v2_enhancement_tests.move`)
- [x] `test_yield_accrual_on_redemption`: Redemption includes proportional yield (covered in `v2_enhancement_tests.move`)
- [ ] `test_depeg_protection`: Depeg scenario uses conservative rate
- [x] `test_normal_vault_unchanged`: Non-yield vaults behave identically to V1 (Covered by annulment fee testing in `v2_hardening_tests.move`)

### Veto Delegation (governance)
- [ ] `test_delegate_veto`: Delegation creates entry in registry
- [ ] `test_revoke_delegation`: Revocation removes entry
- [ ] `test_exercise_veto_kills_proposal`: Veto above threshold kills active proposal
- [ ] `test_exercise_veto_below_threshold`: Veto below threshold has no effect
- [ ] `test_expired_delegation`: Expired delegation cannot be exercised

### Atomic Router (router)
- [ ] `test_mint_and_sell_no`: Atomic mint+swap produces YES position
- [ ] `test_mint_and_sell_yes`: Atomic mint+swap produces NO position
- [ ] `test_router_slippage_protection`: Reverts if slippage exceeds min_out
- [x] `test_router_gas_efficiency`: Gas consumption within expected bounds
- [x] `test_withdraw_performance_fees`: Admin can collect accrued yield fees from vault (covered in `v2_refinement_tests.move`)
- [x] `test_expand_whitelist_via_proposal`: Resource Account can update execution whitelist (covered in `v2_refinement_tests.move`)

## Integration Tests
**How do we test component interactions?**

- [x] **Full dispute lifecycle**: Create proposal → Trade → Oracle resolve → Challenge → Arbitrate → Redeem (covered in `v2_safety_tests.move`)
- [x] **Execution + settlement**: Create proposal with payload → PASS → Finalize → Execute → Verify on-chain effect (covered in `v2_enhancement_tests.move`)
- [x] **Yield collateral e2e**: Deposit stAPT → Mint tokens → Trade → Resolve → Redeem with yield (covered in `v2_enhancement_tests.move`)
- [ ] **Veto kills proposal**: Create → Delegate veto power → Exercise veto → Verify clean exit for all participants
- [ ] **Router + redemption**: Atomic mint+sell → Hold position → Resolution → Redeem winning side
- [x] **Regression**: All existing V1 integration tests (`integration_tests.move`) pass unchanged

## Move Prover Specifications
**What formal properties must hold?**

- [ ] Bond custody: `DisputeBond.bond_amount` is exactly locked in vault; released only on upheld/rejected
- [ ] Execution permission: `execute_payload` can only be called when `status == STATUS_FINALIZED && winning_outcome == 1`
- [ ] Collateral invariant (extended): `total_collateral_locked >= YES_supply = NO_supply` (≥ for yield-bearing)
- [ ] Veto threshold: If `veto_power_accumulated >= total_supply * veto_kill_threshold_bps / 10000`, proposal must be killed
- [ ] Fee bounds: `base_fee_rate_bps <= effective_fee <= max_fee_rate_bps`

## Test Data
**What data do we use for testing?**

- Reuse existing test helpers from `integration_tests.move` (proposal creation, market seeding)
- Mock stAPT created via extended `faucet.move` with configurable exchange rate
- Hardcoded arbitration panel addresses for test scenarios
- Price sequences for volatility fee testing: stable, volatile, extreme

## Manual Testing
**What requires human validation?**

- [ ] OIDC social login flow (Google/Apple) on testnet
- [ ] Gas sponsorship: first 5 trades are free, 6th trade requires gas
- [ ] Dispute UI: challenge button appears during window, disappears after
- [ ] "Quick Buy" router integration in frontend trading terminal
