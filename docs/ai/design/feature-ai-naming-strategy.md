---
phase: design
title: System Design & Architecture - AI Naming Strategy
description: Define the technical architecture, components, and data flow for the AI Token Naming integration
---

# System Design & Architecture: AI Naming Strategy

## Architecture Overview

```mermaid
graph TD
    Client[Frontend UI] -->|User inputs proposal text| Backend[Node.js Action Backend]
    Backend -->|Summarize and generate ticker| Gemini[Gemini 1.5 Flash Model]
    Gemini -.->|Returns JSON {ticker, category}| Backend
    Backend -.->|Suggested metadata| Client
    Client -->|User confirms & signs TX| Blockchain[Aptos Blockchain]
    
    subgraph On-Chain
        Blockchain --> Autocrat[autocrat::submit_proposal]
        Autocrat --> Vault[vault::initialize_vault]
        Vault -->|Generate Token Sets| FA[Fungible Assets]
    end
```

## Component Breakdown

1. **Smart Contracts (Move)**
   - `autocrat::submit_proposal`: Update function signature to accept `proposal_ticker: vector<u8>` and `proposal_category: vector<u8>`. Ensure it passes these properly to `vault::initialize_vault`, while preserving the `10 USDC` listing fee collection logic.
   - `vault::initialize_vault` & `vault::create_token_set`: Will use `proposal_ticker` instead of parsing large description strings. Token derivation will precisely use the pattern `[Ticker] [ID] - [Branch] [Result]`.

2. **Frontend UI**
   - The Dapp Proposal Creation screen: When the user fills out `description` and `success_metric`, we'll add an intermediate step or "Generate Ticker" button. This queries the backend API.
   - User reviews the auto-generated Ticker and category.
   - Uses the generated properties when constructing and sending the payload for `submit_proposal`.

3. **Backend Integration (Node.js)**
   - Create a lightweight server or Next.js API route that accepts the content, invokes the `@google/generative-ai` SDK with Gemini 1.5 Flash, and enforces structured JSON output. Let's use the node integration as suggested: `{"ticker": "MKTFB", "category": "Marketing"}`.

## Data Models

**Move Struct Changes:**
- The on-chain `Token Name` will be exactly format: `[Ticker] [ID] - [Branch] [Result]` (e.g. "KOL 42 - Pass YES")
- The on-chain `Token Symbol` will be format: `[Ticker][ID][B][R]` (e.g. "KOL42PY").
  
**API JSON Example:**
```json
// Request
{
  "summary": "Hire KOL for Facebook marketing to increase app downloads",
  "metric": "Reach 5000 app downloads in 30 days"
}

// Response
{
  "ticker": "MKTFB",
  "category": "Marketing"
}
```

## Constraints / Trade-offs
- Max token name is 32 chars on Aptos standard `Metadata` for Fungible Asset. Given Ticker is 3-5 chars, `ID` is up to 6 chars, our formula uses max `5 + 1 + 6 + 3 + 8(Pass YES) = 23 chars`. This is perfectly within safety bounds.
- Small LLM latency should be kept < 2 seconds so the User UI generation is fairly instant.
