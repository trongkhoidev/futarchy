import { create } from 'zustand';

/**
 * PRODUCTION STORE (Zero-Mock Policy)
 * All state is fetched from the Aptos blockchain or Indexer.
 * Demo data has been purged.
 */
export const useStore = create((set, get) => ({
  // --- Global Protocol Config ---
  governanceConfig: {
    premiumBps: 0n,
    minTradingWindow: 0n,
    minVetoThreshold: 0n,
    listingFee: 0n,
  },
  setGovernanceConfig: (config) => set({ governanceConfig: config }),

  // --- Proposal State ---
  proposals: [],
  proposalsLoading: true,
  setProposals: (proposals) => set({ proposals, proposalsLoading: false }),
  
  // --- Market Data (Real-time caching) ---
  marketData: {},
  setMarketData: (poolAddress, data) => set((state) => ({
    marketData: { ...state.marketData, [poolAddress]: data },
  })),

  // --- Historical Data (Events based) ---
  priceHistory: {}, // keyed by pool address
  setPriceHistory: (poolAddress, history) => set((state) => ({
    priceHistory: { ...state.priceHistory, [poolAddress]: history },
  })),

  // --- UI State ---
  selectedProposal: null,
  setSelectedProposal: (proposal) => set({ selectedProposal: proposal }),
  isSubmitting: false,
  setIsSubmitting: (val) => set({ isSubmitting: val }),
}));
