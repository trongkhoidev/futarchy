---
feature: DIVE Oracle Integration
status: Phase 2 - Design
---

# Design: DIVE Oracle Integration

## 1. Architecture Overview
DIVE acts as a **Push Oracle**. The off-chain Swarm monitors the chain, processes data, and calls the `oracle_adapter` module.

```mermaid
graph TD
    Proposal[Autocrat Proposal] -->|RESOLVED| Swarm[DIVE AI Swarm]
    Swarm -->|Research| Evidence[Web/APIs/Social]
    Swarm -->|Consensus| AdminWallet[Whitelisted DIVE Reporter]
    AdminWallet -->|resolve_with_dive| Adapter[Oracle Adapter]
    Adapter -->|set_pending_resolution| Autocrat[Autocrat V2]
    Autocrat -->|24h window| Dispute[Challenge Portal]
```

## 2. Data Models & Changes

### `oracle_adapter.move`
- Remove: `switchboard` imports and logic.
- Add: `ReporterCapability` resource to authorize DIVE wallet.
- `ProposalResolution` resource: stores `result: bool` and `evidence_url: String`.

### `config.move`
- `GovernanceConfig`: Add `dive_reporter_address`.

## 3. Interfaces

### Move View Functions
- `get_dive_reasoning(proposal_id)`: returns result and evidence link.

### Entry Functions
- `resolve_with_dive(signer, proposal_id, result, evidence_url)`:
    - Asserts `signer == dive_reporter`.
    - Updates resolution state.
    - Calls `autocrat::set_pending_resolution`.

## 4. Frontend Components
- **DIVE Evidence Card**: A specialized UI block in `ProposalDetail.jsx` showing the AI swarm's summary and research links.
- **Smart Create**: Simplified form in `CreateProposal.jsx` where `oracle_address` is defaulted to the DIVE adapter.
