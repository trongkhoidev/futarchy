---
phase: planning
title: "Planning: Production Hardening & Governance Loop"
description: "Closing the self-governance loop, finalizing economic precision, and securing automated execution."
feature: production-hardening
depends-on: advanced-logic
status: in-progress
---

# Project Planning & Task Breakdown

## Milestones
- [ ] **Milestone 1: Self-Governance** — Protocol can successfully update its own configuration via proposal execution.
- [ ] **Milestone 2: Economic Robustness** — Calibrated Gaussian sigma and verified math precision for real-world assets.
- [ ] **Milestone 3: Security Hardening** — Full suite of safety tests for edge cases and formal verification successful.

## Task Breakdown

### Phase 1: Governance Loop Closure (High Priority)
- [x] **Task 1.1**: Implement `config::update_config_internal` (restricted to `executor`).
- [x] **Task 1.2**: Implement `ACTION_UPDATE_CONFIG` in `dispatcher.move`.
- [x] **Task 1.3**: Add `update_arbitration_panel` and `update_treasury` actions.

### Phase 2: Economic & Math Hardening
- [x] **Task 2.1**: Implement `autocrat::validate_sigma` to ensure market efficiency.
- [ ] **Task 2.2**: Implement property-based tests for Gaussian invariant over real liquidity ranges ($10^6$ to $10^{12}$ units).

### Phase 3: Security & Verification
- [x] **Task 3.1**: Implement AIP-11 Script Hash validation in `executor.move`.
- [ ] **Task 3.2**: Create `v2_safety_tests.move` covering disputed cancellations and execution failures.
- [ ] **Task 3.3**: Final formal verification of `vault` and `autocrat` with Move Prover.

## Dependencies
- Phase 1 is required for the protocol to be decentralized (removing admin dependency).
- Phase 2 ensures the PM-AMM remains stable under whale trades.
