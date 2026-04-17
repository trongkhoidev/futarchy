---
phase: planning
title: "Planning: Futarchy Protocol on Aptos"
description: "Task breakdown, milestones, dependencies, timeline, and risks for the Futarchy Protocol implementation."
feature: futarchy-protocol
---

# Project Planning & Task Breakdown

## Milestones
**What are the major checkpoints?**

- [x] **Milestone 1: Smart Contract Foundation** — Vault + Autocrat modules compiled, unit-tested, and passing Move Prover verification on local environment.
- [x] **Milestone 2: AMM & Oracle Integration** — Gaussian PM-AMM and Switchboard Oracle Adapter functional; end-to-end proposal lifecycle works locally.
- [x] **Milestone 3: Devnet Deployment** — All modules published to Aptos Devnet; faucet and initial markets initialized.
- [x] **Milestone 4: Frontend MVP** — React dashboard with market explorer, trading terminal, governance hub, and portfolio; connected to TS-SDK.
- [x] **Milestone 5: Beta Testing & Refinement** — Live sports/news market beta on testnet, community feedback collected, parameters tuned.

## Task Breakdown
**What specific work needs to be done?**

### Phase 1: Foundation — Smart Contracts Core (Weeks 1-3)

#### 1.1 Project Scaffolding
- [x] Task 1.1.1: Initialize Move project: `aptos move init --name aptos_futarchy`
- [x] Task 1.1.2: Configure `Move.toml` with AptosFramework and Switchboard dependencies
- [x] Task 1.1.3: Set up directory structure (`/sources`, `/scripts`, `/tests`)
- [x] Task 1.1.4: Create Resource Account initialization in `init_module`

#### 1.2 Conditional Vault (vault.move)
- [x] Task 1.2.1: Implement AIP-21 FA metadata creation for YES/NO tokens via `object::create_named_object`
- [x] Task 1.2.2: Implement `mint_conditional_tokens` — deposit collateral, mint 1:1:1 YES + NO tokens
- [x] Task 1.2.3: Implement `redeem_winning_tokens` — burn winning tokens, unlock collateral
- [x] Task 1.2.4: Implement `redeem_both_tokens` — pre-resolution redemption of equal pairs
- [x] Task 1.2.5: Store MintRef/BurnRef in private module resource (Resource Account pattern)
- [x] Task 1.2.6: Write Move Prover specs for collateralization invariant and Ref access control
- [x] Task 1.2.7: Unit tests: `vault_tests.move` — mint, burn, redeem, unauthorized access attempts

#### 1.3 Autocrat Module (autocrat.move)
- [x] Task 1.3.1: Define `Proposal` struct with full lifecycle fields
- [x] Task 1.3.2: Implement `submit_proposal` — create proposal resource, trigger vault + AMM initialization
- [x] Task 1.3.3: Implement TWAP tracking — accumulate time-weighted price snapshots per block
- [x] Task 1.3.4: Implement `finalize_proposal` — compare TWAP, execute or reject
- [x] Task 1.3.5: Implement Signal Threshold check — reject proposals with insufficient market volume
- [x] Task 1.3.6: Unit tests: proposal lifecycle, TWAP edge cases, threshold enforcement

---

### Phase 2: Core Features — AMM & Oracle (Weeks 3-5)

#### 2.1 Gaussian PM-AMM (market.move)
- [x] Task 2.1.1: Implement Gaussian CDF/PDF approximation in Move (fixed-point math)
- [x] Task 2.1.2: Implement `swap` function using Gaussian invariant: `Φ⁻¹(1 - x/L) + Φ⁻¹(1 - y/L) = k`
- [x] Task 2.1.3: Implement `add_liquidity` and `remove_liquidity` with proportional share tracking
- [x] Task 2.1.4: Implement fee collection and distribution (basis points model)
- [x] Task 2.1.5: Implement price calculation view functions (current probability, price impact)
- [x] Task 2.1.6: Unit tests: `market_tests.move` — swap correctness, liquidity math, manipulation simulations, TWAP updates

#### 2.2 Oracle Adapter (oracle_adapter.move)
- [x] Task 2.2.1: Integrate Switchboard `aggregator` module for signature verification
- [x] Task 2.2.2: Implement `resolve_market` — verify TEE signature, extract result, update vault
- [x] Task 2.2.3: Implement `RegexExtractTask` pattern for news (boolean) outcomes
- [x] Task 2.2.4: Implement oracle redundancy — require N-of-M source agreement
- [x] Task 2.2.5: Implement staleness check — reject oracle data older than `max_staleness_seconds`
- [x] Task 2.2.6: Unit tests: valid/invalid signatures, stale data, multi-source consensus

#### 2.3 End-to-End Integration
- [x] Task 2.3.1: Integration test: full proposal lifecycle (create → trade → resolve → redeem)
- [x] Task 2.3.2: Integration test: whale manipulation scenario with TWAP defense
- [x] Task 2.3.3: Move Prover run on all 4 modules — resolve all verification errors (Verification running, unblocked z3 mismatch)

---

### Phase 3: Testnet Deployment & Oracle Configuration (Week 5-6)

#### 3.1 Deployment
- [x] Task 3.1.1: Write `deploy_testnet.sh` script with `aptos move publish` commands
- [x] Task 3.1.2: Deploy all modules to Aptos Devnet under named address `futarchy_addr`
- [x] Task 3.1.3: Verify deployment — call view functions and confirm on-chain state

#### 3.2 Oracle Job Configuration
- [x] Task 3.2.1: Configure Switchboard Aggregator for API-Sports (football/NBA scores)
- [x] Task 3.2.2: Configure Switchboard Aggregator for GNews (news event verification)
- [x] Task 3.2.3: Test oracle jobs end-to-end: fetch → sign → verify on testnet (local simulation)
- [x] Task 3.2.4: Set up cranking service (TypeScript) to trigger oracle updates

---

### Phase 4: Frontend Development (Weeks 6-9)

#### 4.1 Project Setup
- [x] Task 4.1.1: Initialize React + Tailwind CSS project (Vite)
- [x] Task 4.1.2: Set up Aptos TS SDK and wallet adapter (Petra/Martian)
- [x] Task 4.1.3: Implement global state management for wallet connection and market data
- [x] Task 4.1.4: Responsive design for mobile (v0.1)

#### 4.2 Market Explorer
- [x] Task 4.2.1: Market card component with YES/NO prices (probability display)
- [x] Task 4.2.2: Category filter (Sports / News / Governance)
- [x] Task 4.2.3: Sort by volume, liquidity, expiry date
- [x] Task 4.2.4: Search functionality across market descriptions

#### 4.3 Trading Terminal
- [x] Task 4.3.1: Order form (Buy YES / Buy NO) with amount input
- [x] Task 4.3.2: Probability slider showing price impact from PM-AMM math
- [x] Task 4.3.3: Transaction signing and submission via wallet adapter
- [x] Task 4.3.4: Real-time price updates via polling logic

#### 4.4 Governance Hub
- [x] Task 4.4.1: Proposal listing with PASS/FAIL market delta visualization
- [x] Task 4.4.2: Settlement countdown timer and status markers
- [x] Task 4.4.3: Finalization trigger component for RESOLVED proposals
- [x] Task 4.4.4: TWAP progress indicator and PASS/FAIL metrics

#### 4.5 Portfolio & Ledger
- [x] Task 4.5.1: Position tracker — current holdings across all markets
- [x] Task 4.5.2: PnL calculator — realized and unrealized gains
- [x] Task 4.5.3: Transaction history ledger
- [x] Task 4.5.4: Redemption interface for resolved markets

#### 4.6 UI Polish
- [x] Task 4.6.1: Responsive design (mobile-first breakpoints)
- [x] Task 4.6.2: Dark mode theme (Premium Glassmorphism)
- [x] Task 4.6.3: Loading states, error handling, and empty states
- [x] Task 4.6.4: Animations and micro-interactions for trading actions

---

### Phase 5: Beta Testing & Refinement (Weeks 9-11)

#### 5.1 Beta Launch
- [x] Task 5.1.1: Deploy frontend to Vercel, connected to Aptos Testnet
- [x] Task 5.1.2: Set up testnet token faucet for beta users
- [x] Task 5.1.3: Create initial markets: 1 live sports event + 1 live news event

#### 5.2 Monitoring & Analysis
- [x] Task 5.2.1: Monitor market accuracy — do prices converge to actual probabilities?
- [x] Task 5.2.2: Monitor oracle reliability — latency, uptime, data accuracy
- [x] Task 5.2.3: Monitor AMM performance — slippage, LP returns, liquidity depth

#### 5.3 Parameter Tuning
- [x] Task 5.3.1: Adjust Gaussian liquidity parameter (σ) based on observed trading patterns
- [x] Task 5.3.2: Tune TWAP window duration and premium thresholds
- [x] Task 5.3.3: Adjust Signal Threshold for governance proposals
- [x] Task 5.3.4: Refine oracle aggregation rules based on testnet experience

## Dependencies
**What needs to happen in what order?**

```mermaid
graph LR
    A[1.1 Scaffolding] --> B[1.2 Vault]
    A --> C[1.3 Autocrat]
    B --> D[2.1 PM-AMM]
    B --> E[2.2 Oracle Adapter]
    C --> D
    D --> F[2.3 Integration Tests]
    E --> F
    F --> G[3.1 Testnet Deploy]
    E --> H[3.2 Oracle Config]
    G --> H
    H --> I[3.2.4 Cranking Service]
    G --> J[4.1 Frontend Setup]
    J --> K[4.2 Market Explorer]
    J --> L[4.3 Trading Terminal]
    J --> M[4.4 Governance Hub]
    J --> N[4.5 Portfolio]
    K --> O[4.6 UI Polish]
    L --> O
    M --> O
    N --> O
    O --> P[5.1 Beta Launch]
    I --> P
    P --> Q[5.2 Monitoring]
    Q --> R[5.3 Parameter Tuning]
```

### External Dependencies
- **Switchboard On-Demand SDK**: Must be available and compatible with current Aptos testnet
- **API-Sports Free Tier**: Rate limits and available endpoints must support test volume
- **GNews Free Tier**: Rate limits must support event verification queries
- **Aptos Testnet**: Must be stable and accessible during development

### Internal Dependencies
- Vault module must be complete before AMM can reference token metadata
- Autocrat must be complete before integration tests can run full lifecycle
- Oracle Adapter must be integrated before testnet deployment has meaningful resolution
- All Move modules must pass Move Prover before testnet deployment

## Timeline & Estimates
**When will things be done?**

| Phase | Duration | Effort | Target |
|---|---|---|---|
| Phase 1: Foundation | 3 weeks | ~120 hours | Week 3 |
| Phase 2: Core Features | 2 weeks | ~80 hours | Week 5 |
| Phase 3: Testnet Deployment | 1 week | ~30 hours | Week 6 |
| Phase 4: Frontend | 3 weeks | ~120 hours | Week 9 |
| Phase 5: Beta & Tuning | 2 weeks | ~60 hours | Week 11 |
| **Total** | **~11 weeks** | **~410 hours** | |

**Buffer**: +2 weeks for unknowns (Switchboard integration complexity, Move Prover issues, API changes).

## Risks & Mitigation
**What could go wrong?**

| Risk | Severity | Likelihood | Mitigation |
|---|---|---|---|
| Gaussian CDF/PDF implementation in Move fixed-point math is complex and error-prone | High | Medium | Use well-tested approximation algorithms (e.g., Abramowitz & Stegun); extensive unit testing with known values |
| Switchboard On-Demand SDK may have limited Aptos support or breaking changes | High | Medium | Pin SDK version; maintain fallback to simulated oracle for testing; engage Switchboard community early |
| Free API tiers (API-Sports, GNews) may have restrictive rate limits | Medium | Medium | Implement caching; use multiple API keys; plan upgrade path to paid tiers |
| Move Prover may have difficulty with complex Gaussian math specs | Medium | High | Write targeted specs (access control, collateralization) rather than full functional verification of AMM math |
| Aptos testnet instability or breaking upgrade during development | Medium | Low | Use local devnet for dev; pin framework version; maintain CI with testnet smoke tests |
| Low user engagement during beta testing | Low | Medium | Seed markets with real-time sports events; provide generous testnet faucet; promote in Aptos community channels |

## Resources Needed
**What do we need to succeed?**

### Team / Roles
- **Move Smart Contract Developer** (1-2): Vault, Autocrat, AMM, Oracle modules
- **Frontend Developer** (1): React + Tailwind dashboard
- **DevOps / Infra** (0.5): Testnet deployment, cranking service, CI/CD
- **Designer** (0.5): Polymarket-inspired UI/UX design system

### Tools & Services
- Aptos CLI and Move compiler
- Move Prover (formal verification toolchain)
- Switchboard On-Demand SDK and dashboard
- API-Sports account (free tier)
- GNews account (free tier)
- Vercel (frontend hosting)

### Infrastructure
- Aptos Testnet access
- Switchboard Aggregator configuration
- CI/CD pipeline (GitHub Actions recommended)
- Monitoring dashboard for oracle uptime and market metrics

### Documentation & Knowledge
- [Aptos Move Documentation](https://aptos.dev/build/smart-contracts)
- [AIP-21 Fungible Asset Standard](https://github.com/aptos-foundation/AIPs/blob/main/aips/aip-21.md)
- [Switchboard Aptos Documentation](https://docs.switchboard.xyz/docs-by-chain/aptos)
- [Prediction Market AMM Paper (Gaussian Invariant)](https://github.com/Apostlex0/PredictionMarket_AMM)
- [MetaDAO / Futarchy Reference Architecture](https://www.reflexivityresearch.com/all-reports/metadao-overview)
