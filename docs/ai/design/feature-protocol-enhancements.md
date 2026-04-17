---
phase: design
title: "System Design: Futarchy Protocol Enhancements (V2)"
description: "Architecture changes, data models, API extensions, and component design for dispute resolution, automated execution, yield collateral, and UX improvements."
feature: protocol-enhancements
depends-on: futarchy-protocol
status: draft
---

# System Design & Architecture

## Architecture Overview
**How does V2 extend the existing architecture?**

V2 adds 3 new logical layers on top of the existing modular Autocrat system. No existing module is replaced; all changes are additive or extend existing structs/functions.

```mermaid
graph TD
    subgraph "New: Safety Layer"
        DISP[Dispute Logic<br/>Challenge Window + Bond]
        ARB[Arbitration Panel<br/>Multi-sig Override]
    end

    subgraph "New: Efficiency Layer"
        YIELD[Yield Manager<br/>stAPT Tracking]
        DYNFEE[Dynamic Fees<br/>Volatility Multiplier]
    end

    subgraph "New: Growth Layer"
        ROUTER[Atomic Router<br/>Mint + Swap]
        VETO[Veto Registry<br/>Delegated Kill]
    end

    subgraph "Existing: Core Protocol"
        AUTO[autocrat.move]
        VAULT[vault.move]
        MKT[market.move]
        ORA[oracle_adapter.move]
        MGR[manager.move]
    end

    DISP -->|extends| ORA
    DISP -->|new status| AUTO
    ARB -->|multi-sig check| DISP
    YIELD -->|collateral tracking| VAULT
    DYNFEE -->|fee override| MKT
    ROUTER -->|atomic call| VAULT
    ROUTER -->|atomic call| MKT
    VETO -->|kill threshold| AUTO
    AUTO -->|execution via| MGR
```

### Key Design Principle: Backward Compatibility

All changes must preserve the existing proposal lifecycle:
```
submit_proposal → [TRADING] → finalize_proposal → [RESOLVED/REJECTED]
                                    ↓ (V2 addition)
                              [PENDING_DISPUTE] → [DISPUTED] → [FINALIZED]
```

Existing tests and integrations must continue to work. New features are opt-in or configurable.

---

## Data Models
**What data structures change or are added?**

### Modified Structs

#### Proposal (autocrat.move) — Extended Fields

```move
struct Proposal has key {
    // ... all existing fields remain unchanged ...

    // V2 additions:
    dispute_window_end: u64,        // timestamp when challenge window closes (0 = no window)
    dispute_bond_amount: u64,       // calculated bond: max(500 USDC, 1% of Market TVL)
    disputer: address,              // address of current disputer (0x0 if none)
    dispute_status: u8,             // 0=None, 1=Challenged, 2=Upheld (Refunded), 3=Rejected
    execution_payload: vector<u8>,  // BCS-encoded entry function call
    veto_power_accumulated: u128,   // accumulated delegated veto weight (simulated or LP-share based)
}
```

New status constants:
```move
const STATUS_PENDING_DISPUTE: u8 = 6;  // Oracle resolved, in challenge window
const STATUS_DISPUTED: u8 = 7;         // Active dispute, awaiting arbitration
const STATUS_FINALIZED: u8 = 8;        // Post-dispute, final resolution
```

#### GlobalConfig (autocrat.move) — Extended Fields

```move
struct GlobalConfig has key {
    // ... existing fields ...

    // V2 additions:
    dispute_window_seconds: u64,    // default: 86400 (24 hours)
    default_dispute_bond: u64,      // default bond amount in collateral tokens
    arbitration_panel: vector<address>,  // multi-sig addresses
    arbitration_threshold: u64,     // required signers (e.g., 2 of 3)
    listing_fee: u64,               // APT fee for permissionless market creation
    veto_kill_threshold_bps: u64,   // 3300 = 33%
}
```

#### LiquidityPool (market.move) — Extended Fields

```move
struct LiquidityPool has key {
    // ... existing fields ...

    // V2 additions:
    last_price_yes: u128,           // previous price snapshot for velocity calc
    last_price_timestamp: u64,      // timestamp of last price snapshot
    base_fee_rate_bps: u64,         // original fee rate (floor)
    max_fee_rate_bps: u64,          // volatility ceiling
    volatility_multiplier: u128,    // current dynamic multiplier (SCALE-based)
}
```

#### ConditionalVault (vault.move) — Extended Fields

```move
struct ConditionalVault has key {
    // ... existing fields ...

    // V2 additions:
    is_yield_bearing: bool,                 // true if collateral is stAPT
    initial_exchange_rate: u128,            // stAPT/APT rate at vault creation
    accumulated_yield: u64,                 // tracked yield (delta exchange rate)
    performance_fee_bps: u64,               // default: 1000 (10%)
}
```

### New Structs

#### DisputeBond (vault.move or new dispute.move)

```move
struct DisputeBond has key {
    proposal_address: address,
    disputer: address,
    bond_amount: u64,
    collateral_metadata: Object<Metadata>,
    filed_at: u64,
    status: u8,  // 0=Active, 1=Returned, 2=Slashed
}
```

#### VetoRegistry (new governance.move)

```move
struct VetoRegistry has key {
    delegations: vector<VetoDelegation>,
    total_delegated_power: u128,
}

struct VetoDelegation has store {
    delegator: address,
    delegate: address,
    power: u128,
    expires_at: u64,
}
```

#### ArbitrationVote (autocrat.move or new dispute.move)

```move
struct ArbitrationVote has key {
    proposal_address: address,
    votes: vector<ArbitratorVote>,
}

struct ArbitratorVote has store, drop {
    arbitrator: address,
    nullify: bool,  // true = vote to Nullify & Refund; false = vote to Dismiss challenge
    timestamp: u64,
}
```

---

## API Design
**How do components communicate?**

### New/Modified Entry Functions

#### Dispute Flow (oracle_adapter.move)

| Function | Parameters | Description |
| :--- | :--- | :--- |
| `propose_resolution` | `account: &signer, proposal_address: address, aggregator_address: address, update_data: vector<vector<u8>>, max_staleness_seconds: u64` | Replaces direct resolution; starts 24h dispute window instead of immediate finalization |
| `challenge_resolution` | `account: &signer, proposal_address: address, bond_amount: u64` | Files dispute with USDC bond; bond is max(500 USDC, 1% TVL) |
| `arbitrate_dispute` | `account: &signer, proposal_address: address, nullify: bool` | Arbitration panel member votes to nullify market and refund all participants |
| `finalize_after_window` | `account: &signer, proposal_address: address` | Finalizes resolution after challenge window expires with no dispute |

#### Execution (autocrat.move)

| Function | Parameters | Description |
| :--- | :--- | :--- |
| `execute_payload` | `account: &signer, proposal_address: address` | Triggers the stored execution payload via Resource Account after PASS + finalization |

#### Dynamic Fees (market.move)

| Function | Parameters | Description |
| :--- | :--- | :--- |
| `update_volatility_fee` | `pool_address: address` | Internal function called during swap; adjusts fee based on price velocity |
| `set_fee_bounds` | `admin: &signer, pool_address: address, base_bps: u64, max_bps: u64` | Admin sets fee floor and ceiling |

#### Yield Collateral (vault.move)

| Function | Parameters | Description |
| :--- | :--- | :--- |
| `initialize_yield_vault` | `admin: &signer, proposal_constructor_ref: &ConstructorRef, proposal_id: u64, collateral_metadata: Object<Metadata>, name_prefix: String` | Creates a yield-bearing variant of `ConditionalVault` |
| `claim_yield` | `account: &signer, proposal_address: address` | Distributes accrued staking yield to token holders |

#### Veto (new governance.move)

| Function | Parameters | Description |
| :--- | :--- | :--- |
| `delegate_veto` | `account: &signer, delegate: address, power: u128, duration_seconds: u64` | Delegates veto power to a trusted address |
| `revoke_delegation` | `account: &signer, delegate: address` | Revokes a previous delegation |
| `exercise_veto` | `account: &signer, proposal_address: address` | Delegate exercises accumulated veto power; kills proposal if threshold met |

#### Router (new router.move)

| Function | Parameters | Description |
| :--- | :--- | :--- |
| `mint_and_sell_no` | `account: &signer, proposal_address: address, pool_address: address, amount: u64, min_out: u64` | Atomic: mint YES+NO → sell NO → user holds YES position |
| `mint_and_sell_yes` | `account: &signer, proposal_address: address, pool_address: address, amount: u64, min_out: u64` | Atomic: mint YES+NO → sell YES → user holds NO position |

---

## Component Breakdown
**What are the major building blocks?**

### Smart Contract Changes

1. **`autocrat.move`** (MODIFY) — Add dispute status states, execution payload dispatch, veto threshold check, permissionless proposal creation with listing fee
2. **`oracle_adapter.move`** (MODIFY) — Replace immediate resolution with optimistic 2-phase: propose → wait → finalize/dispute
3. **`vault.move`** (MODIFY) — Add yield-bearing collateral support, dispute bond escrow
4. **`market.move`** (MODIFY) — Add dynamic fee calculation based on price velocity
5. **`manager.move`** (MODIFY) — Expose Resource Account signer for execution payload dispatch; implement `Registry` for whitelisting target modules (`aptos_framework`, `futarchy_addr`) for execution.
6. **`governance.move`** (NEW) — Veto delegation registry and threshold enforcement
7. **`router.move`** (NEW) — Atomic batch trading entry points (mint + swap)

### Frontend Changes

8. **Dispute UI** — Challenge button during dispute window, bond staking interface, arbitration status display
9. **Wallet Adapter** — OIDC/Keyless integration via `@aptos-labs/wallet-adapter-react` keyless plugin
10. **Gas Sponsorship** — Paymaster integration in transaction submission flow
11. **Batch Trading UI** — "Quick Buy YES/NO" button that uses the router module

---

## Design Decisions
**Why did we choose this approach?**

| Decision | Choice | Rationale | Alternatives Considered |
| :--- | :--- | :--- | :--- |
| **Dispute Location** | Extend `oracle_adapter.move` | Oracle adapter is already the bridge to external data; dispute is fundamentally about oracle correctness | New standalone `dispute.move` module (adds module coupling) |
| **Bond Escrow** | Store dispute bonds in vault's collateral store | Vault already manages collateral custody and has `extend_ref` for controlled release | Separate escrow account (unnecessary complexity) |
| **Execution Dispatch** | Use `manager.move`'s existing `SignerCapability` | Resource Account already exists and has managed permissions; avoid creating new signer capabilities | Direct `aptos_framework::transaction_context` dispatch (security risk) |
| **Dynamic Fee Storage** | Add fields to `LiquidityPool` struct | Keeps fee logic co-located with swap logic; avoids cross-module reads during hot path | Separate `FeeConfig` resource (extra storage reads per swap) |
| **Veto as Separate Module** | New `governance.move` | Delegation logic is independent of proposal mechanics; cleaner separation of concerns | Embed in `autocrat.move` (bloats an already large module) |
| **Router Pattern** | New `router.move` as `friend` of vault + market | Atomic composition requires calling internal mint + swap in sequence; `friend` gives access without exposing public entry points that bypass safety checks | Script-based (less composable, harder to test) |

### Patterns Applied

- **Optimistic Verification Pattern**: Accept oracle results by default; only challenge if suspected invalid — reduces gas for the 99% happy path
- **Progressive Enhancement**: All new features are additive; existing flow works unchanged unless new config fields are set
- **Resource Account Delegation**: Leverage the existing `manager.move` SignerCapability for execution, following Aptos best practices

---

## Non-Functional Requirements
**How should the system perform?**

### Performance
- Dispute flow adds zero latency to non-disputed markets (only time-lock delay)
- Dynamic fee computation is O(1) — single price comparison per swap
- Router atomic transaction stays under Aptos max gas limit (~10,000 gas units)
- stAPT yield calculation uses simple ratio math (no external calls during swap)

### Scalability
- Dispute bonds use existing vault storage model — no new Tables or SmartVectors
- Veto delegations stored as a simple vector (sufficient for < 1000 delegators; use SmartVector if needed)
- One `DisputeBond` resource per active dispute (cleaned up after resolution)

### Security
- **Dispute Bond**: Non-refundable if frivolous — disincentivizes spam
- **Execution Payload**: Restricted to Resource Account capabilities; cannot upgrade modules or transfer beyond treasury
- **Veto Power**: Delegations expire; cannot be retroactively applied to already-finalized proposals
- **Dynamic Fees**: Admin-configurable ceiling prevents fee gouging
- **Move Prover**: New specs required for dispute bond custody, execution permission boundary, and veto threshold invariant

### Reliability
- If arbitration panel is unresponsive for >72 hours, market auto-finalizes with original oracle result (deadlock prevention)
- stAPT depeg: Vault tracks initial exchange rate; redemption uses the lower of (current rate, initial rate) to prevent under-collateralization
- Paymaster exhaustion: Graceful fallback to user-paid gas; frontend shows clear messaging
