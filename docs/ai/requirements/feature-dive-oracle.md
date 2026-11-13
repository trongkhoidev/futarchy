---
feature: DIVE Oracle Integration
status: Phase 1 - Requirements
priority: High
---

# Feature: DIVE Oracle Integration (Zero-Friction AI Swarm)

## 1. Problem Statement
Setting up Switchboard aggregators for every Futarchy proposal is a high-friction process that requires technical knowledge of price feeds and gRPC logic. This complexity discourages non-technical users from launching new markets.

## 2. Goals
- Replace Switchboard with **DIVE (Decentralized Intelligence Verification Engine)**.
- Enable **Natural Language Proposals**: Users describe success metrics in plain text.
- Maintain **Optimistic Security**: Keep the 24h challenge window for human dispute.
- **Push-based Resolution**: DIVE swarm resolves outcomes off-chain and pushes to Aptos.

## 3. User Stories
- **As a Creator**, I want to launch a proposal by just typing "Did we reach 10k users?" without configuring a price oracle.
- **As a Voter**, I want to see the **AI Reasoning** (why DIVE decided PASS/FAIL) before the challenge window ends.
- **As a Disputer**, I want to challenge DIVE's result if I believe the AI swarm was misled.

## 4. Success Criteria
- [ ] `oracle_adapter.move` refactored to remove Switchboard dependencies.
- [ ] `resolve_with_dive` function implemented with Reporter Whitelist.
- [ ] Frontend displays DIVE's detailed reasoning and evidence links.
- [ ] Automated bot successfully triggers `resolve_with_dive` upon swarm consensus.

## 5. Constraints & Risks
- **AI Hallucinations**: Mitigation via bonded dispute mechanism and arbitration panel.
- **Reporter Security**: The DIVE authorized wallet must be highly secure (Resource Account/Multisig).
