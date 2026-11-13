export const FUTARCHY_ADDR = import.meta.env.VITE_FUTARCHY_ADDR || '0x17b68c7217596bc6de48e147975ad887308c51bff9cd51165b29d0b9c503e569';
export const USDC_METADATA = import.meta.env.VITE_USDC_METADATA || '0xe1ebac1d5207136cdbd8f83e900bafca316ea0f5af3d56c26b54346149caf825';
export const ORACLE_ADAPTER_ADDR = FUTARCHY_ADDR; // The adapter is part of the same package

// Module function paths
export const MODULE = {
  autocrat: `${FUTARCHY_ADDR}::autocrat`,
  market: `${FUTARCHY_ADDR}::market`,
  vault: `${FUTARCHY_ADDR}::vault`,
  router: `${FUTARCHY_ADDR}::router`,
  oracle: `${FUTARCHY_ADDR}::oracle_adapter`,
  config: `${FUTARCHY_ADDR}::autocrat`,
  governance: `${FUTARCHY_ADDR}::governance`,
  faucet: `${FUTARCHY_ADDR}::faucet`,
  dispatcher: `${FUTARCHY_ADDR}::dispatcher`,
};

// Price scale: on-chain prices are 10^12, we display as 0-100%
export const PRICE_SCALE = 1_000_000_000_000n;
export const PRICE_DECIMALS = 12;

// USDC has 6 decimals
export const USDC_DECIMALS = 6;
export const USDC_SCALE = 1_000_000;

// Proposal status codes mapped from autocrat.move
export const PROPOSAL_STATUS = {
  1: { label: 'Trading', color: 'yes', bg: 'bg-yes/10 text-yes border-yes/20' },
  3: { label: 'Resolved', color: 'brand', bg: 'bg-brand/10 text-brand border-brand/20' },
  4: { label: 'Cancelled', color: 'gray', bg: 'bg-gray-500/10 text-gray-400 border-gray-500/20' },
  5: { label: 'Rejected', color: 'no', bg: 'bg-no/10 text-no border-no/20' },
  6: { label: 'Pending Dispute', color: 'orange', bg: 'bg-orange-500/10 text-orange-400 border-orange-500/20' },
  7: { label: 'Disputed', color: 'no', bg: 'bg-no/10 text-no border-no/20' },
  8: { label: 'Finalized', color: 'yes', bg: 'bg-yes/10 text-yes border-yes/20' },
  9: { label: 'Aborted', color: 'gray', bg: 'bg-gray-500/10 text-gray-400 border-gray-500/20' },
};

// Navigation items
export const NAV_ITEMS = [
  { id: 'dashboard', label: 'Dashboard', icon: 'LayoutDashboard' },
  { id: 'governance', label: 'Governance', icon: 'Vote' },
  { id: 'portfolio', label: 'Portfolio', icon: 'History' },
  { id: 'monitoring', label: 'Monitoring', icon: 'BarChart3' },
];
