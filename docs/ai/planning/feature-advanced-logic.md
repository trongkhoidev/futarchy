---
phase: planning
title: "Planning: Advanced Protocol Logic & Financialization"
description: "Implementation of LP Tokens as Fungible Assets, and Proposal Cancellation (MetaDAO inspired)."
feature: advanced-logic
---

# Project Planning & Task Breakdown

## Milestones
**What are the major checkpoints?**

- [ ] **Milestone 6: Financialization (LP Tokens)** — Transition the market module from pure internal accounting to issuing standard Aptos Fungible Asset LP tokens.
- [ ] **Milestone 7: Advanced Proposal Management** — Implement MetaDAO-style proposal cancellation/veto mechanisms to handle spam or changed conditions before resolution.

## Task Breakdown
**What specific work needs to be done?**

### Phase 1: Financialization & Liquidity (LP Tokens) [DONE]
- [x] Task 1.1.1: Define LP Token metadata (name, symbol, decimals) and create `MintRef`/`BurnRef` during `create_pool`. Store references in the `LiquidityPool` struct.
- [x] Task 1.1.2: Update `add_liquidity` to mint LP tokens to the user's primary fungible store based on calculated `shares`.
- [x] Task 1.1.3: Update `remove_liquidity` to burn LP tokens from the user's account before releasing reserve tokens.
- [x] Task 1.1.4: Update integration tests to verify LP token issuance, transferability, and burning.

### Phase 2: Advanced Proposal Management (Cancellation) [DONE]
- [x] Task 2.1.1: Define a new status `STATUS_CANCELLED` (e.g., `4`) in `autocrat.move`.
- [x] Task 2.1.2: Implement `cancel_proposal` entry function in `autocrat.move`. Allow the proposal `creator` (or an admin veto) to cancel the proposal *only if* it is still in `STATUS_TRADING`.
- [x] Task 2.1.3: Implement `cancel_vault` in `vault.move`. When cancelled, both PASS and FAIL sets of tokens are essentially "annulled" (or you just allow `redeem_both_tokens` to work without matching outcomes, essentially a 1:1 redemption of any collateral out). 
- [x] Task 2.1.4: Write unit tests verifying that a cancelled proposal immediately halts trading and allows liquidity providers/users to exit cleanly.

## Dependencies

- Phase 1 must be completed and tested before moving to Phase 2 to ensure we don't break the AMM accounting when we introduce early cancellation.
- Aptos framework `fungible_asset` standards strictly apply to LP tokens.
