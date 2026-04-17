---
phase: implementation
title: "Implementation Guide: Futarchy Protocol Enhancements (V2)"
description: "Technical implementation notes, patterns, and code guidelines for V2 protocol enhancements."
feature: protocol-enhancements
depends-on: futarchy-protocol
status: draft
---

# Implementation Guide

## Development Setup
**How do we get started?**

- **Prerequisites**: Same as V1 — Aptos CLI, Move compiler (aptos-node-v1.20.1), Switchboard SDK
- **Additional for stAPT**: Amnis Finance contract address on testnet (or mock stAPT deployed via extended `faucet.move`)
- **Additional for Keyless**: `@aptos-labs/wallet-adapter-react` with AIP-61 plugin

## Code Structure
**How is the code organized?**

### New Files
```
sources/
├── governance.move        # NEW — Veto delegation registry
├── router.move            # NEW — Atomic batch trading
```

### Modified Files
```
sources/
├── autocrat.move          # MODIFY — Dispute states, execution, veto, permissionless
├── oracle_adapter.move    # MODIFY — Optimistic 2-phase resolution
├── vault.move             # MODIFY — Bond escrow, yield tracking
├── market.move            # MODIFY — Dynamic fee calculation
├── manager.move           # MODIFY — Expose signer to autocrat
├── faucet.move            # MODIFY — Mock stAPT for testing
```

### Naming Conventions (Established)
- Error constants: `ERR_<DESCRIPTION>: u64 = <code>`
- Status constants: `STATUS_<NAME>: u8 = <value>`
- Structs: PascalCase with `has key` for top-level resources
- Module visibility: `public(friend)` for cross-module calls, `public entry` for user-facing
- Fixed-point math: All use `math_utils::SCALE` (10^12) — **do not introduce a new scale**

## Implementation Notes
**Key technical details to remember:**

### Dispute Mechanism
- `resolve_with_switchboard` currently calls `autocrat::resolve_proposal_metric` directly (line 48 of `oracle_adapter.move`)
- Refactor: Instead of calling `resolve_proposal_metric`, store the oracle result in a pending state and start the challenge window
- `autocrat::resolve_proposal_metric` is `public(friend)` to `oracle_adapter` — this relationship stays but the call is deferred

### Execution Payload
- `manager.move` already has `get_signer() acquires ModuleData` as `public(friend)`
- Currently only `friend futarchy_addr::autocrat` is NOT declared — must add `friend` declaration
- `execution_payload: vector<u8>` already exists in `Proposal` struct but is unused
- Execution dispatch will use `aptos_framework::transaction_context` or a structured call pattern

### Dynamic Fees
- Current `fee_rate_bps` is `30` (set in `create_pool` at line 102 of `market.move`)
- Fee is computed in `swap` at lines 126-127: `let fee = (amount_in * fee_rate_bps) / 10000`
- Dynamic: Replace `pool.fee_rate_bps` with `calculate_dynamic_fee(pool)` which considers price change velocity
- Must preserve the existing `pool.protocol_fee_share` logic (10% goes to treasury)

### Yield-Bearing Collateral
- `ConditionalVault` stores `collateral_metadata: Object<Metadata>` — stAPT would be a different metadata object
- Yield tracking: Record `initial_exchange_rate` at vault creation; on redemption, compute `current_rate / initial_rate` to determine yield
- Critical: `total_collateral_locked` must still equal the sum of minted conditional tokens in base units

### Patterns & Best Practices
- **Friend pattern**: Cross-module calls use `public(friend)` — avoid `public` for sensitive operations
- **Object model**: Pools and vaults use `object::create_named_object` or `create_sticky_object` — new resources follow this pattern
- **ExtendRef**: All resource accounts that need to sign use `ExtendRef` stored in the parent struct
- **Move Prover**: Use `pragma aborts_if_is_partial` for complex functions; `pragma opaque` for math functions

## Error Handling
**How do we handle failures?**

### New Error Codes (reserve ranges per module)
- `autocrat.move`: 110-119 (dispute/veto errors)
- `oracle_adapter.move`: 10-19 (dispute-specific oracle errors)
- `vault.move`: 110-119 (bond/yield errors)
- `market.move`: 10-19 (dynamic fee errors)
- `governance.move`: 1-10 (delegation errors)
- `router.move`: 1-10 (atomic operation errors)

### Execution Failure Strategy
- If execution payload fails, the proposal remains in `STATUS_FINALIZED` with `execution_status = FAILED`
- Users can still redeem winning tokens — execution failure does not block settlement
- Admin can retry execution with a corrected payload

## Security Notes
**What security measures are in place?**

### Critical Security Areas
1. **Execution payload privilege boundary**: Resource Account can only call entry functions on whitelisted modules; cannot upgrade packages or modify module code
2. **Dispute bond custody**: Bonds are held by the vault's existing `extend_ref`-controlled account — same security model as collateral
3. **Veto delegation integrity**: Delegations are stored per-user; only the delegator can create/revoke; expired delegations cannot be exercised
4. **Dynamic fee manipulation**: Fees are bounded by admin-configured min/max; attacker cannot force zero fees or infinite fees
5. **stAPT depeg protection**: Vault uses `min(current_rate, initial_rate)` for redemption — never pays out more than deposited value
