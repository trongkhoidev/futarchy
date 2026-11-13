---
phase: planning
title: Implementation Plan - AI Naming Strategy
description: Task breakdown, estimates, and execution order for the AI Naming Strategy
---

# Implementation Plan: AI Naming Strategy

## Task Breakdown

### Phase 1: Smart Contract Modifications (autocrat.move & vault.move)
- [x] **Task 1.1**: Update `vault::initialize_vault` signature to accept `proposal_ticker` and `proposal_category` instead of `name_prefix`.
- [x] **Task 1.2**: Refactor `vault::create_token_set` to take `proposal_ticker: String` and `proposal_id: u64` to generate Token Names `[Ticker] [ID] - [Branch] [Result]` and Token Symbols `[Ticker][ID][B][R]`.
- [x] **Task 1.3**: Update `autocrat::submit_proposal` signature exactly as described (accept `vector<u8>` for `proposal_ticker` and `proposal_category`) and pass them structurally down to `initialize_vault`.
- [x] **Task 1.4**: Ensure 10 USDC listing fee logic stays unchanged and works correctly with new parameters.
- [x] **Task 1.5**: Update tests suite in `sources/` to provide the new `proposal_ticker` and `proposal_category` parameters.

### Phase 2: Backend AI Naming Service (Node.js)
- [x] **Task 2.1**: Initialize a new `backend` Node.js express project inside the workspace.
- [x] **Task 2.2**: Install `@google/generative-ai` and `express` dependencies.
- [x] **Task 2.3**: Create a `POST /api/generate-ticker` endpoint.
- [x] **Task 2.4**: Implement Gemini 1.5 Flash structured output mode. The prompt parses `summary` and `metric` and returns JSON with `ticker` (3-5 uppercase letters) and `category`.
- [x] **Task 2.5**: Set up basic error handling and CORS logic for the frontend.

### Phase 3: Frontend Integration
- [x] **Task 3.1**: Inside `CreateProposal.jsx`, integrate a UI flow to call the backend `/api/generate-ticker` prior to building the payload.
- [x] **Task 3.2**: Add `ticker` and `category` state to the form or a review step where the user confirms the generated data.
- [x] **Task 3.3**: Update the `buildPayload` call to pass `proposal_ticker` and `proposal_category` vectors to `autocrat::submit_proposal`.

### Phase 4: Testing & Deployment
- [x] **Task 4.1**: Test the local Express server endpoint manually using curl.
- [x] **Task 4.2**: Test the frontend integration: verify the user experience from typing -> generating ticker -> submitting tx.
- [x] **Task 4.3**: Run `aptos move test` locally to ensure all token logic and invariant passes.

## Implementation Order
1. Phase 1 (Move modules & tests)
2. Phase 2 (Express Backend + Gemini)
3. Phase 3 (Frontend React Integration)
4. Phase 4 (End-to-End Testing)

## Risks & Considerations
- **Risk**: Gemini API exceeding rate limits.
  - *Mitigation*: The feature is currently bounded by standard generative usage. We can implement a try/catch and fallback to a default ticker (e.g. `PROP`) if the API fails.
- **Risk**: Aptos Token Naming limitations.
  - *Mitigation*: Ticker strictly constrained by Prompt instruction to 3-5 chars, so Token Names remain under 32 bytes safely.
