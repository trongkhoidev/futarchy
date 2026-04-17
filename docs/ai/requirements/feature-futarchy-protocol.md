---
phase: requirements
title: "Requirements: Futarchy Protocol on Aptos"
description: "Requirements & problem understanding for the Futarchy governance and prediction market protocol on the Aptos blockchain."
feature: futarchy-protocol
source: "Kế Hoạch Phát Triển Futarchy Aptos.docx"
---

# Requirements & Problem Understanding

## Problem Statement
**What problem are we solving?**

- **Core Problem**: Traditional DAO governance suffers from voter apathy, whale influence, low information incentives, and no accountability for wrong decisions. Voters decide both *what* the organization should value and *how* to achieve it — a dual responsibility that leads to inefficiency, populism, and rational ignorance.
- **Who is affected?**: DAO participants, token holders, protocol developers, and any community relying on on-chain governance for treasury allocation, protocol upgrades, or strategic decisions.
- **Current workaround**: Simple token-weighted voting (e.g., Snapshot, Governor) where majority opinion or whale influence drives outcomes with no economic cost for incorrect decisions. Sports and news prediction markets exist primarily on Ethereum/Solana (Polymarket, MetaDAO) but lack the resource-safety and parallel execution advantages of Aptos.

## Goals & Objectives
**What do we want to achieve?**

### Primary Goals
1. **Implement Futarchy Governance on Aptos** — Build a "Modular Autocrat" system that enables market-driven governance: "voting on values, betting on beliefs."
2. **Prediction Markets for Sports & News** — Provide high-engagement, real-world event markets (sports scores, news outcomes) as the initial product and entry point for user adoption.
3. **Conditional Vault using AIP-21 FA Standard** — Implement conditional YES/NO token minting and redemption using Aptos Fungible Asset standard with full collateralization invariants.
4. **Gaussian PM-AMM** — Deploy a specialized Prediction Market AMM that concentrates liquidity using Gaussian invariants, solving impermanent loss for LPs at probability extremes.
5. **Switchboard Oracle Integration** — Use Switchboard On-Demand pull-based oracles for gas-efficient, TEE-secured resolution of Web2 data, featuring an **Optimistic Resolution** (24h window) for news markets.
6. **Collateral Strategy** — Standardize on **Stablecoin-only (USDC)** as collateral to ensure prediction prices directly reflect event probability without APT price distortion.
7. **Professional Frontend** — Build a Polymarket-inspired React + Tailwind CSS dashboard with market explorer, trading terminal, governance hub, and portfolio views.

### Secondary Goals
- Testnet-first deployment strategy with free API tiers (API-Sports, GNews)
- Formal verification via Move Prover for vault security
- TWAP-based resolution to prevent flash manipulation
- Community challenge windows for disputed news outcomes
- WebSocket real-time streaming for exchange-grade UX

### Non-Goals (Explicitly Out of Scope for V1)
- Mainnet deployment (this plan covers testnet only)
- Cross-chain markets or bridge integrations
- Custom token launchpad or IDO features
- Mobile native application (web-responsive only)
- Complex multi-outcome markets (V1 is binary YES/NO only)

## User Stories & Use Cases
**How will users interact with the solution?**

### Governance Participant
- As a **DAO member**, I want to propose a governance action with a measurable success metric so that the community can bet on whether the action will benefit the protocol.
- As a **DAO member**, I want to vote on *values* (which KPIs to optimize) and let the market decide the *policies*, so that governance decisions are driven by economic evidence rather than opinion.

### Prediction Market Trader
- As a **trader**, I want to browse active sports and news markets, see real-time YES/NO prices (probabilities), and place bets by buying outcome tokens so that I can profit from accurate predictions.
- As a **trader**, I want to view my portfolio with realized/unrealized PnL and transaction history so that I can track my performance.
- As a **trader**, I want to deposit collateral and receive YES + NO tokens so that I can take positions on either side of a market.
- As a **trader**, I want to redeem my winning tokens for the underlying collateral after market resolution so that I realize my profit.

### Liquidity Provider
- As an **LP**, I want to provide liquidity to prediction markets using the PM-AMM so that I can earn **70% of the 0.1% fixed trading fees** while minimizing impermanent loss.
- As an **LP**, I want to see how the Gaussian AMM concentrates my liquidity around current probabilities so that I understand my risk exposure.

### Market Creator
- As a **market creator**, I want to propose a new sports event or news event with specific resolution criteria so that others can trade on the outcome.
- As a **market creator**, I want to define the collateral type, trading window duration, and success metrics for my market.

### Edge Cases
- Markets where the oracle feed fails or returns ambiguous data → Challenge Window / dispute mechanism required.
- Markets with insufficient liquidity → Signal Threshold prevents proposal execution; market gracefully rejected.
- Attempted whale manipulation → TWAP resolution makes sustained manipulation exponentially expensive.
- Oracle front-running → Aptos encrypted mempool provides native MEV protection.

## Success Criteria
**How will we know when we're done?**

### Functional Criteria
- [ ] Autocrat module manages full proposal lifecycle (Ideation → Market Init → Trading → Resolution)
- [ ] Conditional Vault mints/burns YES/NO tokens using AIP-21 FA standard with collateralization invariant: `Total YES Supply = Total NO Supply = Total Collateral Locked`
- [ ] PM-AMM with Gaussian invariant is deployed and handles trades with concentrated liquidity
- [ ] Switchboard On-Demand oracle resolves sports and news markets using verified TEE signatures
- [ ] Frontend displays market explorer, trading terminal, governance hub, and portfolio
- [ ] Users can connect Petra/Martian wallet, deposit collateral, trade tokens, and redeem winnings

### Performance Benchmarks
- Sub-second trade confirmation leveraging Aptos Block-STM parallel execution
- AMM provides deep liquidity even at probability extremes (>0.9 or <0.1)
- Oracle resolution latency < 30 seconds from event conclusion
- UI updates in real-time via WebSocket streaming

### Security Criteria
- Move Prover formally verifies MintRef/BurnRef access control
- No unauthorized token creation or destruction possible
- TWAP prevents flash-loan-style governance attacks
- Multiple oracle sources required for market resolution (redundancy)

## Constraints & Assumptions
**What limitations do we need to work within?**

### Technical Constraints
- **Blockchain**: Aptos (Move language, Block-STM execution)
- **Token Standard**: Must use AIP-21 Fungible Asset standard (not legacy Coin)
- **Oracle**: Switchboard On-Demand (pull-based, TEE-secured)
- **AMM Model**: Gaussian PM-AMM (0.1% Fixed Fee: 70% LP, 20% Treasury, 10% Oracle Cranker)
- **Frontend**: React + Tailwind CSS, Aptos TypeScript SDK

### Business Constraints
- Testnet-only for Phase 1; free API tiers (API-Sports, GNews) during development
- Must demonstrate viability with sports + news market categories before mainnet consideration
- Community feedback loop required before mainnet launch

### Assumptions
- Switchboard On-Demand SDK is available and functional on Aptos testnet
- API-Sports and GNews free tiers provide sufficient data for testnet beta
- Users have access to Aptos-compatible wallets (Petra, Martian)
- Move Prover toolchain is stable for formal verification
- The Gaussian PM-AMM model (Brownian motion assumption) adequately models real-world event probabilities

1. **Challenge/Dispute Mechanism**: **Optimistic Resolution** — Results accepted unless challenged within 24 hours. Disputes require a **USDC bond** and are resolved by a **DAO Council Multi-sig** (Arbitration Panel).
2. **Collateral Token**: **Stablecoin-only (USDC)** — Preferred on Aptos for simple UX and accurate price signal.
3. **Fee Structure**: **0.1% Fixed Fee** — Allocated: 70% LPs | 20% Treasury | 10% Oracle Cranker (**Instant Gas Rebate** to signer).
4. **Integration with Existing Code**: **Start Fresh** — Build modular architecture using AIP-21 FA and Gaussian PM-AMM (Lookup Table).

## Deployment Roadmap (Aptos Testnet)

### Phase 1: Modular Core (Weeks 1-3)
- Deploy Vault and Autocrat modules using a Resource Account.
- Implement Gaussian Lookup Table for probability pricing.

### Phase 2: Oracle & Resolution (Weeks 4-5)
- Initialize Switchboard Aggregators on Aptos Testnet.
- Configure Sports (API-SPORTS) and News (GNews) oracle jobs with 24h optimistic windows.

### Phase 3: UI & Cranker Service (Weeks 6-8)
- Launch React/Tailwind frontend (Stacked Layout, Ledger view).
- Deploy automated Cranker bot funded by 10% fee rebate.

### Phase 4: Formal Verification
- Use Move Prover to guarantee collateral safety and resolution invariants.
