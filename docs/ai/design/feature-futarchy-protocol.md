---
phase: design
title: "System Design: Futarchy Protocol on Aptos"
description: "Architecture, data models, APIs, and component design for the Modular Autocrat Futarchy system."
feature: futarchy-protocol
---

# System Design & Architecture

## Architecture Overview
**What is the high-level system structure?**

The Futarchy Protocol follows a **Modular Autocrat** architecture with four on-chain pillars and a React-based frontend. All on-chain modules are written in Move for the Aptos blockchain.

```mermaid
graph TD
    subgraph "Frontend (React + Tailwind)"
        UI[Dashboard UI]
        ME[Market Explorer]
        TT[Trading Terminal]
        GH[Governance Hub]
        PF[Portfolio & Ledger]
    end

    subgraph "Client Layer (TypeScript)"
        SDK[Aptos TS SDK]
        SWSDK[Switchboard SDK]
        WS[WebSocket Streamer]
        CRANK[Cranking Service]
    end

    subgraph "Aptos Blockchain (Move)"
        AUTO[Autocrat Module<br/>Governance Logic]
        VAULT[Conditional Vault<br/>AIP-21 FA Controller]
        AMM[PM-AMM Engine<br/>Gaussian Invariant]
        ORA[Oracle Adapter<br/>Switchboard Integration]
    end

    subgraph "External Data"
        SB[Switchboard Network<br/>TEE Nodes]
        SPORTS[API-Sports<br/>Free Tier]
        NEWS[GNews API<br/>Free Tier]
    end

    UI --> SDK
    ME --> SDK
    TT --> SDK
    GH --> SDK
    PF --> SDK
    CRANK --> SWSDK
    WS --> SDK

    SDK --> AUTO
    SDK --> VAULT
    SDK --> AMM
    SWSDK --> ORA

    AUTO --> VAULT
    AUTO --> AMM
    AMM --> VAULT
    ORA --> AMM

    SB --> ORA
    SPORTS --> SB
    NEWS --> SB
```

### Key Components and Responsibilities

| Component | Responsibility | Technology |
|---|---|---|
| **Autocrat Module** | Proposal lifecycle, state transitions, TWAP tracking, governance execution | Move (Aptos) |
| **Conditional Vault** | AIP-21 FA minting/burning of YES/NO tokens, collateral locking/unlocking | Move (Aptos) |
| **AMM Engine** | Gaussian invariant trading, fee distribution (70/20/10), liquidity management | Move (Aptos) |
| **Oracle Adapter** | Switchboard verification, Optimistic Resolution (24h window), Dispute handling (DAO Multi-sig) | Move (Aptos) |
| **Frontend Dashboard** | Trading Terminal UX, Stacked Layout, Portfolio Ledger view | React + Tailwind CSS |
| **Cranking Service** | Automated bot for data pulls, incentivized by 10% instant gas rebate | TypeScript |

## Data Models
**What data do we need to manage?**

### On-Chain Resources (Move Structs)

#### Proposal (Autocrat Module)
```move
struct Proposal has key {
    id: u64,
    creator: address,
    description: String,
    success_metric: String,           // e.g., "token price > $5 after 30 days"
    collateral_type: Object<Metadata>, // AIP-21 FA metadata reference
    trading_window_start: u64,        // timestamp
    trading_window_end: u64,          // timestamp
    pass_market_id: u64,              // AMM pool ID for YES tokens
    fail_market_id: u64,              // AMM pool ID for NO tokens
    twap_pass: u128,                  // running TWAP for PASS market
    twap_fail: u128,                  // running TWAP for FAIL market
    status: u8,                       // 0=Pending, 1=Trading, 2=Resolving (Optimistic), 3=Resolved, 4=Disputed, 5=Rejected
    resolution_timestamp: u64,        // When optimistic resolution was proposed
    winning_outcome: u8,              // Tentative outcome
    execution_payload: vector<u8>,    // encoded on-chain action to execute
}
```

#### ConditionalVault (Vault Module)
```move
struct ConditionalVault has key {
    proposal_id: u64,
    collateral_metadata: Object<Metadata>,
    yes_token_metadata: Object<Metadata>,
    no_token_metadata: Object<Metadata>,
    mint_ref_yes: MintRef,
    burn_ref_yes: BurnRef,
    mint_ref_no: MintRef,
    burn_ref_no: BurnRef,
    total_collateral_locked: u64,
    resolved: bool,
    winning_outcome: u8,  // 0=unresolved, 1=YES, 2=NO
}
```

#### LiquidityPool (AMM Module)
```move
struct LiquidityPool has key {
    pool_id: u64,
    yes_reserve: u64,
    no_reserve: u64,
    liquidity_param: u128,      // σ parameter for Gaussian invariant
    total_lp_shares: u64,
    fee_rate_bps: u64,          // Fixed 0.1% (10 bps)
    fee_dist_lp_bps: u64,       // 7000 (70%)
    fee_dist_treasury_bps: u64, // 2000 (20%)
    fee_dist_cranker_bps: u64,  // 1000 (10%)
    cumulative_volume: u128,
}
```

#### OracleConfig (Oracle Adapter)
```move
struct OracleConfig has key {
    aggregator_address: address,
    min_confirmations: u8,
    max_staleness_seconds: u64,
    challenge_period_seconds: u64, // 24 hours (86400s)
    dispute_bond: u64,             // USDC bond required to challenge
    arbitration_council: address,  // DAO Multi-sig address
}
```

### Data Flow

```mermaid
sequenceDiagram
    participant User
    participant Frontend
    participant Autocrat
    participant Vault
    participant AMM
    participant Oracle
    participant Switchboard

    User->>Frontend: Create Proposal
    Frontend->>Autocrat: submit_proposal(description, metric, collateral)
    Autocrat->>Vault: create_vault(proposal_id, collateral_metadata)
    Vault-->>Autocrat: vault_created (yes/no token metadata)
    Autocrat->>AMM: init_pool(yes_metadata, no_metadata, liquidity_param)
    AMM-->>Autocrat: pool_ids

    User->>Frontend: Deposit Collateral & Mint Tokens
    Frontend->>Vault: mint_conditional_tokens(amount)
    Vault-->>User: YES tokens + NO tokens (1:1:1 ratio)

    User->>Frontend: Trade YES/NO tokens
    Frontend->>AMM: swap(token_in, amount_in, min_out)
    AMM-->>User: token_out

    Note over Autocrat: Trading window expires...

    User->>Frontend: Resolve Market
    Frontend->>Switchboard: fetch_signed_quote()
    Switchboard-->>Frontend: signed_oracle_data
    Frontend->>Oracle: verify_and_resolve(aggregator, signed_data)
    Oracle->>AMM: set_outcome(pool_id, winning_side)
    Oracle->>Vault: resolve_vault(proposal_id, outcome)

    User->>Frontend: Redeem Winning Tokens
    Frontend->>Vault: redeem(winning_tokens)
    Vault-->>User: collateral returned
```

## API Design
**How do components communicate?**

### On-Chain Entry Functions (Move Public Entry Points)

#### Autocrat Module
| Function | Parameters | Description |
|---|---|---|
| `submit_proposal` | `account: &signer, description: String, metric: String, collateral_meta: Object<Metadata>, window_seconds: u64` | Creates a new governance proposal |
| `finalize_proposal` | `account: &signer, proposal_id: u64` | Checks TWAP delta and executes or rejects proposal |

#### Vault Module
| Function | Parameters | Description |
|---|---|---|
| `mint_conditional_tokens` | `account: &signer, proposal_id: u64, amount: u64` | Deposits collateral, mints equal YES + NO tokens |
| `redeem_winning_tokens` | `account: &signer, proposal_id: u64` | Burns winning tokens, returns collateral |
| `redeem_both_tokens` | `account: &signer, proposal_id: u64, amount: u64` | Burns equal YES + NO, returns collateral (pre-resolution) |

#### AMM Module
| Function | Parameters | Description |
|---|---|---|
| `swap` | `account: &signer, pool_id: u64, token_in_meta: Object<Metadata>, amount_in: u64, min_amount_out: u64` | Executes a trade using Gaussian invariant |
| `add_liquidity` | `account: &signer, pool_id: u64, yes_amount: u64, no_amount: u64` | Adds balanced liquidity to pool |
| `remove_liquidity` | `account: &signer, pool_id: u64, lp_shares: u64` | Removes liquidity, returns proportional tokens |
| `claim_cranker_rebate`| `account: &signer, amount: u64` | Directly transfers 10% gas rebate to transaction signer |

#### Oracle Adapter
| Function | Parameters | Description |
|---|---|---|
| `propose_resolution` | `account: &signer, proposal_id: u64, signed_data: vector<u8>` | Starts 24h optimistic window |
| `challenge_resolution` | `account: &signer, proposal_id: u64, bond: &FungibleAsset` | Disputes optimistic result, moves to Governance/Arbitration |
| `finalize_resolution` | `account: &signer, proposal_id: u64` | Settles market after challenge window expires |

### Frontend ↔ Blockchain (TypeScript SDK)
- **Connection**: `AptosConfig` → Testnet endpoint
- **Wallet Integration**: Petra / Martian wallet adapters
- **Transaction Building**: `AptosClient.signAndSubmitTransaction()`
- **View Functions**: Read proposal state, pool reserves, user balances via `AptosClient.view()`

## Component Breakdown
**What are the major building blocks?**

### Smart Contracts (Move)
1. **`autocrat.move`** — Governance orchestrator, proposal state machine, TWAP calculator
2. **`vault.move`** — AIP-21 FA controller, collateral management, mint/burn/redeem logic
3. **`market.move`** — Gaussian PM-AMM, swap math, liquidity provision, fee distribution
4. **`oracle_adapter.move`** — Switchboard signature verification, data normalization, multi-source checks

### Frontend (React)
1. **Market Explorer** — Categorized market list with probability cards, search/filter, sorting by volume
2. **Trading Terminal** — Order form, probability slider, price impact preview, order book visualization
3. **Governance Hub** — Proposal listing, PASS/FAIL market delta display, "Vote on Values" interface
4. **Portfolio & Ledger** — Position tracker, PnL calculator, transaction history

### Infrastructure
1. **Cranking Service** — Background TypeScript process that triggers Switchboard On-Demand data fetches
2. **WebSocket Streamer** — Real-time price/orderbook updates to frontend
3. **Deployment Scripts** — `deploy_testnet.sh`, Move.toml configuration

## Design Decisions
**Why did we choose this approach?**

| Decision | Choice | Rationale | Alternatives Considered |
|---|---|---|---|
| **Blockchain** | Aptos | Resource-oriented Move for asset safety; Block-STM for parallel execution; encrypted mempool for MEV protection | Ethereum (high gas), Solana (MetaDAO exists but different architecture) |
| **Token Standard** | AIP-21 Fungible Asset (USDC) | Modern standard; USDC used for both collateral and dispute bonds to simplify UI/UX | Legacy Coin standard / mixed assets |
| **AMM Model** | Gaussian PM-AMM (Lookup Table) | Uses on-chain lookup table for CDF/PDF to ensure gas-efficient, sub-second execution | Mathematical approximation (high gas) |
| **Oracle** | Switchboard (Optimistic) | 24h challenge window; DAO Council Multi-sig resolution for disputed events | Instant resolution (centralized risk) |
| **Fee Structure** | 0.1% Fixed (70/20/10) | 10% instant gas rebate for crankers incentivizes real-time data pulls | Manual cranking without incentives |
| **Frontend** | React + Tailwind | Industry standard for DeFi dashboards, rich component ecosystem, responsive design | Vue/Svelte (smaller ecosystem), Next.js (SSR unnecessary for pure dApp) |

### Patterns Applied
- **Resource Account Pattern**: Contract-controlled account holds MintRef/BurnRef — no private key, managed by module logic
- **`init_module` Pattern**: One-time initialization on publish for global config, resource accounts, oracle setup
- **Hot Potato Pattern**: Conditional tokens lack `store` ability, forcing interaction through deterministic FungibleStores

## Non-Functional Requirements
**How should the system perform?**

### Performance
- Trade confirmation: <1 second (Aptos Block-STM parallel execution)
- AMM swap computation: O(1) per trade (Gaussian CDF/PDF lookup)
- Oracle resolution: <30 seconds from Switchboard quote to on-chain state update
- Frontend real-time updates: <500ms latency via WebSocket

### Scalability
- Each proposal creates isolated resources (vault + pools) — no shared state bottleneck
- Parallel execution handles concurrent trades across different markets
- Cranking service can be horizontally scaled across oracle jobs

### Security
- **Formal Verification**: Move Prover ensures no unauthorized mint/burn, no double-spend
- **TWAP Resolution**: Exponentially expensive to manipulate sustained price
- **Oracle Redundancy**: Multiple API sources required for resolution consensus
- **MEV Protection**: Aptos encrypted mempool prevents front-running
- **Challenge Windows**: News market disputes allow community arbitration before finalization

### Reliability
- Resource Account pattern ensures vault funds are always accessible by contract logic
- Collateralization invariant: `YES_supply = NO_supply = Collateral_locked` (mathematically guaranteed)
- Graceful degradation: markets with insufficient liquidity are auto-rejected (Signal Threshold)
