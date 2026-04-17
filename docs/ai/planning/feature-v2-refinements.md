---
phase: planning
title: "Planning: Futarchy V2 Refinements"
description: "Addressing critical bugs and gaps found in the V2 code review, including math precision and observability."
feature: v2-refinements
depends-on: protocol-enhancements
status: in-progress
---

# Project Planning & Task Breakdown

## Milestones
- [ ] **Milestone 1: Mathematical Integrity** — Precise calculation of exponential and logarithmic functions for consistent pricing.
- [ ] **Milestone 2: Observability** — All major state transitions and trades emitted as events for historical indexing.
- [ ] **Milestone 3: Guardrail Safety** — Formal verification of veto power and whitelisted execution successful.

## Task Breakdown

### Phase 1: Critical Arithmetic fixes
- [x] **Task 1.1**: Fix integer division bug in `math_utils::exp` by scaling before division.
- [x] **Task 1.2**: Implement property-based tests for `exp` and `ln` with edge cases (small values, large values, 0).

### Phase 2: Observability & Events
- [x] **Task 2.1**: Define `Events` resource and store in `Proposal` or a global `EventStore`.
- [x] **Task 2.2**: Emit `ProposalCreatedEvent` in `submit_proposal`.
- [x] **Task 2.3**: Emit `ProposalStatusChangedEvent` in `finalize_proposal`, `challenge_resolution`, and `arbitrate_dispute`.
- [x] **Task 2.4**: Emit `TradeEvent` in `market::swap`.

### Phase 3: Governance & Security Guardrails
- [ ] **Task 3.1**: Implement aggregate veto signal per proposal (allow multiple delegates to reach the 33% threshold).
- [ ] **Task 3.2**: Add `v2_safety_tests.move` coverage for `veto_proposal` and whitelisting failure in `execute_payload`.

## Dependencies
- Must be completed before mainnet beta deployment.
- No changes to existing public function signatures to maintain frontend compatibility.
