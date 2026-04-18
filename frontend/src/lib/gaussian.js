/**
 * Gaussian Invariant Math (Aptos Futarchy V2)
 * Matches market.move implementation for frontend Price Impact and Dynamic Fee calculation.
 * 
 * Formula: Invariant (K) = Sigma * exp(-0.5 * z^2)
 */

const PRECISION = 1e12; // 10^12 scaling used in contract

/**
 * Calculates the current price (probability) based on reserves.
 */
export function calculatePrice(yesReserve, noReserve) {
  const y = Number(yesReserve);
  const n = Number(noReserve);
  if (y + n === 0) return 0.5;
  return y / (y + n);
}

/**
 * Calculates Dynamic Fee (0.3% - 5%)
 * Fee = BaseFee + (VolatilityAdjustment * exp(-z^2/2))
 * logic: Fee increases as we move away from the center (0.5 probability)
 * to compensate for tail risk in Gaussian pools.
 */
export function calculateDynamicFee(yesReserve, noReserve) {
  const price = calculatePrice(yesReserve, noReserve);
  const distance = Math.abs(price - 0.5) * 2; // 0 at center, 1 at tails
  
  const minFee = 0.003; // 0.3%
  const maxFee = 0.050; // 5.0%
  
  // Linear approximation of the Gaussian fee curve
  return minFee + (maxFee - minFee) * (distance * distance);
}

/**
 * Calculates expected payout shares for a given investment.
 */
export function calculateExpectedOutput(amountUSDC, poolData, buyYes = true) {
  if (!poolData || !amountUSDC) return 0;
  
  const amount = Number(amountUSDC);
  const fee = calculateDynamicFee(poolData.yesReserve, poolData.noReserve);
  const netAmount = amount * (1 - fee);
  
  const price = buyYes 
    ? calculatePrice(poolData.yesReserve, poolData.noReserve)
    : 1 - calculatePrice(poolData.yesReserve, poolData.noReserve);
    
  if (price <= 0) return 0;
  
  // Simple approximation: amount / price
  // For production, this should use the integral swap formula if high precision is needed.
  return netAmount / price;
}

/**
 * Enactment Signal Calculation
 * returns true if PASS TWAP is winning by Premium_BPS
 */
export function isEnacting(twapPass, twapFail, premiumBps) {
  const p = BigInt(twapPass);
  const f = BigInt(twapFail);
  const b = BigInt(premiumBps);
  
  if (f === 0n) return p > 0n;
  
  // Formula: p * 10000 > f * (10000 + b)
  return p * 10000n > f * (10000n + b);
}
