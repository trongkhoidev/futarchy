---
phase: requirements
title: Requirements & Problem Understanding - AI Naming Strategy
description: Clarify the problem space, gather requirements, and define success criteria for the AI-Driven Token Naming logic.
---

# Requirements & Problem Understanding: AI Naming Strategy

## Problem Statement
**What problem are we solving?**

- Currently, users must manually provide short names for proposal tokens, leading to inconsistent, unprofessional, and poorly optimized names (e.g., "KOL_FB" vs "facebook-ads").
- Indexers and block explorers struggle to categorize these organically generated names cleanly.
- To enforce DAOPTOS's identity as an "AI-Driven Futarchy", we need to automate and standardize token naming using an AI model.

## Goals & Objectives
**What do we want to achieve?**

- **Primary goals**:
  - Integrate a Small Language Model (Gemini 1.5 Flash via Node.js backend) to analyze the `Proposal Summary` and `Success Metric` and output a standardized `Ticker` (3-5 characters) and `Category`.
  - Update `autocrat::submit_proposal` and `vault::initialize_vault` to accept dynamic `vector<u8>` metadata parameters (`proposal_ticker` and `proposal_category`).
  - Automatically instantiate 4 conditional tokens respecting the invariant:
    - **Token Name**: `[Ticker] [ID] - [Branch] [Result]` (e.g., `KOL 42 - Pass YES`)
    - **Token Symbol**: `[Ticker][ID][B][R]` (e.g., `KOL42PY`)
  - Ensure the 10 USDC listing fee logic correctly executes regardless of naming configuration.
- **Non-goals**:
  - Training our own custom language model from scratch.
  - Fully on-chain AI inference (AI processing is off-chain, generated data pushed on-chain).

## User Stories & Use Cases
**How will users interact with the solution?**

- As a user, I want to type out a verbose proposal description and success metric, and have the system automatically suggest a concise 3-5 character Ticker to use for my conditional tokens.
- As a user submitting a proposal, my 10 USDC fee deduction must process correctly along with the new naming parameters without manual developer intervention.
- As an Indexer/Zero-Mock scanner, I want the Token names and metadata efficiently stored on-chain following a unified convention so I can accurately categorize them in the 2x2 UI matrix.

## Success Criteria
**How will we know when we're done?**

- **Smart Contracts**: `autocrat.move` and `vault.move` are refactored, updated to track the new metadata properties (`ticker` and `category`). Token generation properly appends the branch and result modifiers. 100% of internal tests pass.
- **Off-chain AI**: Node backend utilizes `@google/generative-ai` with a clear system prompt for token naming, returning JSON.
- **Frontend / Full Stack**: The frontend calls the API under the hood and proposes a generated Ticker, successfully executing the updated `submit_proposal` interface.

## Constraints & Assumptions
**What limitations do we need to work within?**

- The 4 conditional tokens per proposal MUST maintain the exact same supply scaling logic as the current Vault setup, representing the formula: `1 USDC <=> 1 Pass-YES + 1 Pass-NO + 1 Fail-YES + 1 Fail-NO`.
- Token Metadata storage limits on Aptos strings (e.g. 32-character limits on Names).

## Questions & Open Items
**What do we still need to clarify?**

- For strings > 32 chars on Token Names: The new format `[Ticker] [ID] - [Branch] [Result]` generally fits in 32 chars (`KOL 1234 - Pass YES` = 19 chars), so it should avoid the truncation edge-cases, but we need to ensure Ticker is strictly restricted.
