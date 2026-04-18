import { MODULE, PRICE_SCALE, USDC_SCALE } from './constants';

/**
 * Converts on-chain price (10^12 scale) to a human-readable percentage (0-100).
 */
export function priceToPercent(priceRaw) {
  if (!priceRaw) return 0;
  const val = typeof priceRaw === 'bigint' ? priceRaw : BigInt(priceRaw);
  return Number((val * 10000n) / PRICE_SCALE) / 100;
}

/**
 * Converts USDC amount from 6-decimal on-chain format to human-readable.
 */
export function formatUSDC(raw) {
  if (!raw) return '0.00';
  const num = Number(raw) / USDC_SCALE;
  return num.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}

/**
 * Converts human-readable USDC to on-chain 6-decimal format.
 */
export function parseUSDC(amount) {
  return Math.floor(parseFloat(amount) * USDC_SCALE);
}

/**
 * Truncates an address for display.
 */
export function truncateAddress(addr) {
  if (!addr) return '';
  return `${addr.slice(0, 6)}...${addr.slice(-4)}`;
}

/**
 * Fetches the global governance configuration (Premium BPS, fees, etc.)
 */
export async function fetchGovernanceConfig(aptos) {
  try {
    const result = await aptos.view({
      payload: {
        function: `${MODULE.config}::get_governance_config_data`,
        functionArguments: [],
      },
    });
    return {
      premiumBps: BigInt(result[0]),
      minTradingWindow: BigInt(result[1]),
      minVetoThreshold: BigInt(result[2]),
      listingFee: BigInt(result[3]),
    };
  } catch (e) {
    console.error("Failed to fetch governance config:", e);
    return null;
  }
}

/**
 * Derives a metadata object address (Fungible Asset) for conditional tokens.
 */
export function deriveMetadataAddress(proposalAddr, isPass, isYes) {
  // Logic: In Move, these are objects created under the proposal or vault.
  // The frontend should fetch these from the Proposal object resource.
  return null; // Placeholder: use fetchProposalData to get these
}

/**
 * Fetches recent PriceUpdate events for a specific pool.
 * Used for "Zero-Mock" historical charts without a full indexer.
 */
export async function fetchPoolEvents(aptos, poolAddr, limit = 100) {
  try {
    const events = await aptos.getModuleEventsByStruct({
      eventStruct: `${MODULE.market}::PriceUpdate`,
      options: {
        limit,
        orderBy: [{ transaction_block_height: "desc" }],
      },
      // Note: In some versions of SDK, you might need to filter by 'pool' field in where clause
    });
    
    return events.map(ev => ({
      time: Number(ev.data.timestamp),
      value: Number(ev.data.new_price) / 1e8, // Normalized 0-1
      volume: Number(ev.data.volume_delta),
    })).reverse();
  } catch (e) {
    console.warn("Event fetching failed for pool:", poolAddr);
    return [];
  }
}

/**
 * Fetches the raw proposal data and extracts conditional token metadata addresses.
 */
export async function fetchProposalData(aptos, proposalAddress) {
  try {
    const [dataResult, disputeResult, passMarketResult, failMarketResult, tradingWindowResult] = await Promise.all([
      aptos.view({ payload: { function: `${MODULE.autocrat}::get_proposal_data`, functionArguments: [proposalAddress] } }),
      aptos.view({ payload: { function: `${MODULE.autocrat}::get_proposal_dispute_info`, functionArguments: [proposalAddress] } }).catch(() => null),
      aptos.view({ payload: { function: `${MODULE.autocrat}::get_pass_market_addr`, functionArguments: [proposalAddress] } }),
      aptos.view({ payload: { function: `${MODULE.autocrat}::get_fail_market_addr`, functionArguments: [proposalAddress] } }),
      aptos.view({ payload: { function: `${MODULE.autocrat}::get_proposal_trading_window`, functionArguments: [proposalAddress] } }).catch(() => [0, 0]),
    ]);
    
    const passMarketAddr = passMarketResult[0];
    const failMarketAddr = failMarketResult[0];

    // Fetch the 4 token metadata addresses
    const [passYes, passNo, failYes, failNo] = await Promise.all([
       aptos.view({ payload: { function: `${MODULE.market}::get_yes_meta`, functionArguments: [passMarketAddr] } }),
       aptos.view({ payload: { function: `${MODULE.market}::get_no_meta`, functionArguments: [passMarketAddr] } }),
       aptos.view({ payload: { function: `${MODULE.market}::get_yes_meta`, functionArguments: [failMarketAddr] } }),
       aptos.view({ payload: { function: `${MODULE.market}::get_no_meta`, functionArguments: [failMarketAddr] } }),
    ]);

    return {
      address: proposalAddress,
      id: Number(dataResult[0]),
      creator: dataResult[1],
      status: Number(dataResult[2]),
      twapPass: BigInt(dataResult[3]),
      twapFail: BigInt(dataResult[4]),
      vetoTotalPower: BigInt(dataResult[5]),
      disputeStatus: disputeResult ? Number(disputeResult[0]) : 0,
      disputer: disputeResult ? disputeResult[1] : null,
      disputeWindowEnd: disputeResult ? Number(disputeResult[2]) : 0,
      proposedMetricResult: disputeResult ? disputeResult[3] : false,
      passMarketAddr,
      failMarketAddr,
      tradingWindowStart: Number(tradingWindowResult[0]),
      tradingWindowEnd: Number(tradingWindowResult[1]),
      tokens: {
        passYes: passYes[0],
        passNo: passNo[0],
        failYes: failYes[0],
        failNo: failNo[0],
      }
    };
  } catch (e) {
    console.warn(`Failed to fetch proposal ${proposalAddress}:`, e);
    return null;
  }
}

/**
 * Fetches market (pool) data from chain.
 */
export async function fetchMarketData(aptos, poolAddress) {
  try {
    const [pricesResult, reservesResult, volumeResult, sigmaResult, feesResult] = await Promise.all([
      aptos.view({ payload: { function: `${MODULE.market}::get_prices`, functionArguments: [poolAddress] } }),
      aptos.view({ payload: { function: `${MODULE.market}::get_reserves`, functionArguments: [poolAddress] } }),
      aptos.view({ payload: { function: `${MODULE.market}::get_cumulative_volume`, functionArguments: [poolAddress] } }),
      aptos.view({ payload: { function: `${MODULE.market}::get_liquidity_param`, functionArguments: [poolAddress] } }),
      aptos.view({ payload: { function: `${MODULE.market}::get_accumulated_fees`, functionArguments: [poolAddress] } }),
    ]);

    return {
      address: poolAddress,
      yesPrice: priceToPercent(pricesResult[0]),
      noPrice: priceToPercent(pricesResult[1]),
      yesReserve: Number(reservesResult[0]),
      noReserve: Number(reservesResult[1]),
      volume: Number(volumeResult[0]),
      sigma: Number(sigmaResult[0]),
      feeYes: Number(feesResult[0]),
      feeNo: Number(feesResult[1]),
    };
  } catch (e) {
    console.warn(`Failed to fetch market ${poolAddress}:`, e);
    return null;
  }
}

/**
 * Builds a transaction payload targeting a futarchy module function.
 */
export function buildPayload(functionPath, args = [], typeArgs = []) {
  return {
    function: functionPath,
    typeArguments: typeArgs,
    functionArguments: args,
  };
}
