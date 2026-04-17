---
phase: planning
title: "Planning: Futarchy Faucet Hardening"
description: "Implementation of rate-limiting, cooldowns, and claim caps to prevent faucet drainage."
feature: faucet-hardening
---

# Project Planning & Task Breakdown

## Milestones
- [x] **Milestone 1: Hardened Logic** — Faucet implements per-user cooldowns and total claim caps.
- [x] **Milestone 2: Formally Verified** — Rate-limiting and access control invariants verified via Move Prover.

## Task Breakdown

### Phase 1: Core Hardening Logic
- [x] **Task 1.1**: Define `UserTracker` resource to store claim history per address.
- [x] **Task 1.2**: Implement cooldown check (e.g., 24 hours) in the `claim` function.
- [x] **Task 1.3**: Implement total claim cap (e.g., 10,000 mUSDC) per address.
- [x] **Task 1.4**: Update `claim` logic to initialize `UserTracker` for new users.

### Phase 2: Administrative Control
- [x] **Task 2.1**: Implement `update_faucet_parameters` to allow admin to change cooldown and caps.
- [x] **Task 2.2**: Implement `set_paused` state to allow emergency halting of the faucet.

### Phase 3: Verification & Testing
- [x] **Task 3.1**: Write Move Prover specifications for `claim` rate-limiting.
- [x] **Task 3.2**: Unit tests: `faucet_tests.move` covering successful claims, cooldown failures, and cap failures.

## Dependencies
- Must be integrated with existing `FaucetConfig` in `faucet.move`.
- Depends on `aptos_framework::timestamp` for cooldown tracking.
