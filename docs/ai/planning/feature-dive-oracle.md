---
feature: DIVE Oracle Integration
status: Phase 3 - Planning
---

# Plan: DIVE Oracle Integration

## Task List

### Phase 1: Smart Contract Refactor
- [ ] **T1.1**: Clean up `oracle_adapter.move` (remove Switchboard).
- [ ] **T1.2**: Implement `Reporter` whitelist logic in `config.move`.
- [ ] **T1.3**: Implement `resolve_with_dive` and `get_dive_reasoning`.
- [ ] **T1.4**: Update tests to use the new DIVE resolution flow.

### Phase 2: Frontend Integration
- [ ] **T2.1**: Update `CreateProposal.jsx` to default to DIVE adapter.
- [ ] **T2.2**: Build `DIVEEvidenceCard.jsx` component for AI reasoning.
- [ ] **T2.3**: Integrate DIVE resolution data into `ProposalDetail.jsx`.

### Phase 3: Off-chain Bridge (Simulation)
- [ ] **T3.1**: Create a script to simulate the DIVE reporter pushing results.
- [ ] **T3.2**: Integration testing: Launch -> Resolve via DIVE -> Challenge Window -> Finalize.

## Effort Estimate
- Move Development: 4h
- Frontend Development: 3h
- Testing & Simulation: 2h
**Total: 9h**
