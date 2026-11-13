import { useState, useEffect } from 'react';
import { useParams, Link } from 'react-router-dom';
import { motion } from 'framer-motion';
import { ArrowLeft, TrendingUp, AlertCircle, ExternalLink, Zap, Shield, CheckCircle2 } from 'lucide-react';
import { GlassCard, ProbabilityBar, StatusBadge } from '../components/ui';
import PriceChart from '../components/PriceChart';
import { useStore } from '../stores/useStore';
import { PROPOSAL_STATUS, MODULE, ORACLE_ADAPTER_ADDR } from '../lib/constants';
import { formatUSDC, truncateAddress, buildPayload, parseUSDC } from '../lib/aptos';
import DIVEEvidenceCard from '../components/DIVEEvidenceCard';
import { useMarketData } from '../hooks/useMarketData';
import { useUSDCBalance } from '../hooks/useAptosBalance';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { toast } from 'sonner';
import { isEnacting, calculateExpectedOutput, calculateDynamicFee } from '../lib/gaussian';

export default function ProposalDetail() {
  const { id } = useParams();
  const { connected, signAndSubmitTransaction, account } = useWallet();
  const { proposals, marketData, governanceConfig, priceHistory } = useStore();
  
  // Find proposal
  const proposal = proposals.find(p => p.address === id);
  
  // Real-time market data hooks (fast polling)
  useMarketData(proposal?.passMarketAddr);
  useMarketData(proposal?.failMarketAddr);
  
  const { data: usdcBalance } = useUSDCBalance();
  const passData = marketData[proposal?.passMarketAddr];
  const failData = marketData[proposal?.failMarketAddr];

  // Local state for trade form
  const [selectedPool, setSelectedPool] = useState('pass'); // 'pass' | 'fail'
  const [isBuyYes, setIsBuyYes] = useState(true);
  const [amount, setAmount] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  const handleTrade = async () => {
    if (!connected || !proposal) return toast.error("Please connect your wallet");
    if (!amount || parseFloat(amount) <= 0) return toast.error("Enter a valid amount");

    setIsSubmitting(true);
    const id = toast.loading("Submitting trade...");

    try {
      // Logic: Use Router (atomic mint + sell) for best CX
      // router::mint_and_sell_no(proposal_addr, amount) -> User holds YES tokens
      const poolAddr = selectedPool === 'pass' ? proposal.passMarketAddr : proposal.failMarketAddr;
      const isSimpleLong = true; // For now default to long positions
      
      let func = "";
      if (selectedPool === 'pass') {
        func = isBuyYes ? `${MODULE.router}::mint_and_sell_no` : `${MODULE.router}::mint_and_sell_yes`;
      } else {
        func = isBuyYes ? `${MODULE.router}::mint_fail_and_sell_no` : `${MODULE.router}::mint_fail_and_sell_yes`;
      }

      const payload = buildPayload(func, [proposal.address, parseUSDC(amount)]);

      const response = await signAndSubmitTransaction({
        sender: account.address,
        data: payload,
      });

      toast.success("Trade confirmed!", { id });
      setAmount('');
    } catch (e) {
      console.error("Trade failed:", e);
      toast.error(e.message || "Transaction rejected", { id });
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleChallenge = async () => {
    if (!connected) return toast.error("Connect wallet");
    const id = toast.loading("Challenging resolution...");
    try {
      // oracle_adapter::challenge_resolution(proposal_addr, outcome)
      const payload = buildPayload(`${MODULE.oracle}::challenge_resolution`, [proposal.address, false]); // demo challenge
      await signAndSubmitTransaction({ sender: account.address, data: payload });
      toast.success("Resolution challenged!", { id });
    } catch (e) {
      toast.error(e.message || "Challenge failed", { id });
    }
  };

  const handleArbitrate = async (outcome) => {
    if (!connected) return toast.error("Connect wallet");
    const id = toast.loading("Arbitrating dispute...");
    try {
      // autocrat::arbitrate_dispute(proposal_addr, outcome)
      const payload = buildPayload(`${MODULE.autocrat}::arbitrate_dispute`, [proposal.address, outcome]);
      await signAndSubmitTransaction({ sender: account.address, data: payload });
      toast.success(`Dispute resolved as ${outcome ? 'PASS' : 'FAIL'}`, { id });
    } catch (e) {
      toast.error(e.message || "Arbitration failed", { id });
    }
  };

  const passNo = passData?.noPrice ?? 50;
  const failYes = failData?.yesPrice ?? 50;

  const enacting = isEnacting(proposal?.twapPass || 0n, proposal?.twapFail || 0n, governanceConfig.premiumBps);

  if (!proposal) return (
    <div className="flex flex-col items-center justify-center min-h-[50vh]">
      <p className="text-gray-400 mb-4">Proposal not found</p>
      <Link to="/" className="text-brand hover:underline">Back to Dashboard</Link>
    </div>
  );

  const twapPass = proposal?.twapPass || 0n;
  const twapFail = proposal?.twapFail || 0n;
  const govConfig = governanceConfig;
  const impactGap = twapPass > 0n ? (Number((twapPass * 10000n) / twapFail) / 100) - 100 : 0;
  const isEnactingActive = isEnacting(twapPass, twapFail, govConfig?.premiumBps || 500n);

  return (
    <div className="max-w-6xl mx-auto space-y-8 animate-in fade-in slide-in-from-bottom-4 duration-500">
      {/* Professional Decision Bar */}
      <div className={`p-6 rounded-2xl flex flex-col md:flex-row items-center justify-between gap-6 border ${isEnactingActive ? 'bg-yes/10 border-yes/20' : 'bg-white/5 border-white/10'}`}>
         <div className="flex items-center space-x-5">
            <div className={`w-14 h-14 rounded-2xl flex items-center justify-center ${isEnactingActive ? 'bg-yes text-white shadow-glow-yes' : 'bg-white/10 text-gray-500'}`}>
               <Zap size={28} />
            </div>
            <div>
               <p className={`text-[10px] font-bold uppercase tracking-widest mb-1 ${isEnactingActive ? 'text-yes' : 'text-gray-400'}`}>
                 Current Signaling State
               </p>
               <h2 className="text-xl font-heading font-bold">
                 {isEnactingActive ? 'CONDITION MET: ENACTING' : 'CONDITION UNMET: STALLING'}
               </h2>
               <p className="text-xs text-gray-500">
                 Pass TWAP premium is {impactGap.toFixed(2)}% (Target: {(Number(govConfig?.premiumBps || 500n) / 100).toFixed(1)}%)
               </p>
            </div>
         </div>

         <div className="flex items-center space-x-6">
            <div className="text-right hidden md:block">
               <p className="text-[10px] text-gray-500 font-bold uppercase mb-1">Impact Gap</p>
               <p className={`text-xl font-heading font-bold ${impactGap >= 5 ? 'text-yes' : 'text-no'}`}>
                 {impactGap > 0 ? `+${impactGap.toFixed(2)}%` : `${impactGap.toFixed(2)}%`}
               </p>
            </div>
            <div className="h-12 w-px bg-white/10 hidden md:block" />
            <div className="flex flex-col items-end">
                <p className="text-[10px] text-gray-500 font-bold uppercase mb-1">Trading Deadline</p>
                <p className="text-sm font-bold font-mono text-white">
                  {proposal.tradingWindowEnd ? new Date(proposal.tradingWindowEnd * 1000).toLocaleString() : 'Loading...'}
                </p>
            </div>
         </div>
      </div>

      {/* Header Info */}
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
        <div className="space-y-4">
          <Link to="/" className="flex items-center space-x-2 text-gray-500 hover:text-white transition-colors text-sm">
            <ArrowLeft size={16} />
            <span>Back to Market Terminal</span>
          </Link>
          <div>
            <div className="flex items-center space-x-3 mb-2">
              <h1 className="text-4xl font-heading font-bold">{proposal.title}</h1>
              <StatusBadge status={proposal.status} statusMap={PROPOSAL_STATUS} />
            </div>
            <div className="flex items-center space-x-4 text-[10px] text-gray-500 font-bold uppercase tracking-widest">
              <span className="flex items-center space-x-1"><div className="w-1.5 h-1.5 rounded-full bg-brand" /> <span>{proposal.category}</span></span>
              <span>•</span>
              <span>Creator: {truncateAddress(proposal.creator)}</span>
              <span>•</span>
              <span>ID #{proposal.id}</span>
            </div>
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
        <div className="lg:col-span-2 space-y-8">
          {/* Market Analysis Chart */}
          <GlassCard className="p-1">
             <div className="p-6 border-b border-white/5 flex items-center justify-between">
                <h3 className="font-heading font-bold text-lg">Market Signal Chart (TWAP)</h3>
                <div className="flex items-center space-x-4 text-[9px] font-bold uppercase tracking-widest">
                   <div className="flex items-center space-x-1.5 text-brand"><div className="w-3 h-0.5 bg-brand" /> <span>PASS TWAP</span></div>
                   <div className="flex items-center space-x-1.5 text-gray-500"><div className="w-3 h-0.5 bg-gray-600 border border-dashed border-gray-400" /> <span>FAIL TWAP</span></div>
                </div>
             </div>
             <div className="p-6">
                <PriceChart 
                  passData={priceHistory[proposal?.passMarketAddr] || []} 
                  failData={priceHistory[proposal?.failMarketAddr] || []}
                  threshold={52.5}
                />
             </div>
          </GlassCard>

          {/* Dispute Portal */}
          {proposal.status >= 3 && (
            <GlassCard className="border-l-4 border-l-no bg-no/5">
              <div className="flex flex-col md:flex-row items-center justify-between gap-6">
                <div className="space-y-2">
                  <h3 className="font-heading font-bold text-lg flex items-center space-x-2">
                    <Shield size={20} className="text-no" />
                    <span>Dispute & Challenge Portal</span>
                  </h3>
                  <p className="text-xs text-gray-500">
                    The resolution can be challenged within the 24h window by posting a bond.
                  </p>
                </div>
                <div className="text-right">
                  <p className="text-[10px] text-gray-500 font-bold uppercase mb-1">Challenge Window</p>
                  <p className="text-xl font-heading font-bold text-no tracking-tighter">
                    {proposal.disputeWindowEnd > (Date.now() / 1000) ? 'ACTIVE: 23:59:12' : 'CLOSED'}
                  </p>
                </div>
              </div>
              <div className="mt-8 pt-6 border-t border-white/5 flex items-center justify-between">
                <div className="flex flex-col">
                  <span className="text-[10px] text-gray-500 font-bold uppercase mb-1">Required Dispute Bond</span>
                  <span className="text-sm font-bold text-white">500.00 USDC</span>
                </div>
                <button className="px-8 py-3 bg-no/10 text-no border border-no/20 rounded-xl font-bold hover:bg-no hover:text-white transition-all text-sm">
                  Challenge Resolution
                </button>
              </div>
            </GlassCard>
          )}

          <GlassCard title="Proposal Details">
            <div className="space-y-8">
              <div>
                <h3 className="text-xs font-bold uppercase tracking-wider text-gray-500 mb-4">Description</h3>
                <p className="text-gray-300 leading-relaxed">{proposal.description}</p>
              </div>
              
              <div className="p-5 rounded-2xl bg-brand/5 border border-brand/10">
                <h4 className="text-[10px] font-bold uppercase text-brand mb-2 flex items-center space-x-2">
                  <CheckCircle2 size={12} />
                  <span>On-Chain Success Metric</span>
                </h4>
                <p className="text-sm text-gray-300 leading-relaxed">{proposal.successMetric}</p>
              </div>
            </div>
          </GlassCard>

          {/* Dual Markets Monitor */}
          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            <GlassCard className="border-l-4 border-l-yes/50">
              <div className="flex justify-between items-center mb-6">
                <h3 className="font-heading font-bold text-lg">If Passes</h3>
                <Link to="#" className="text-gray-600 hover:text-brand transition-colors"><ExternalLink size={16} /></Link>
              </div>
              <div className="space-y-6">
                <div className="flex justify-between items-end">
                  <div className="space-y-1">
                    <p className="text-[10px] text-gray-500 uppercase font-bold">YES Price</p>
                    <p className="text-3xl font-heading font-bold text-yes">{passData?.yesPrice}%</p>
                  </div>
                  <div className="text-right space-y-1">
                    <p className="text-[10px] text-gray-500 uppercase font-bold">NO Price</p>
                    <p className="text-lg font-bold text-gray-400">{passData?.noPrice}%</p>
                  </div>
                </div>
                <ProbabilityBar yes={passData?.yesPrice} no={passData?.noPrice} size="lg" />
                <div className="pt-4 border-t border-white/5 flex justify-between text-[10px] text-gray-500 font-bold uppercase">
                  <span>Liquidity: {formatUSDC(passData?.sigma)}</span>
                  <span>Vol: {formatUSDC(passData?.volume)}</span>
                </div>
              </div>
            </GlassCard>

            <GlassCard className="border-l-4 border-l-no/50">
              <div className="flex justify-between items-center mb-6">
                <h3 className="font-heading font-bold text-lg">If Fails</h3>
                <Link to="#" className="text-gray-600 hover:text-brand transition-colors"><ExternalLink size={16} /></Link>
              </div>
              <div className="space-y-6">
                <div className="flex justify-between items-end">
                  <div className="space-y-1">
                    <p className="text-[10px] text-gray-500 uppercase font-bold">YES Price</p>
                    <p className="text-3xl font-heading font-bold text-no">{failData?.yesPrice}%</p>
                  </div>
                  <div className="text-right space-y-1">
                    <p className="text-[10px] text-gray-500 uppercase font-bold">NO Price</p>
                    <p className="text-lg font-bold text-gray-400">{failData?.noPrice}%</p>
                  </div>
                </div>
                <ProbabilityBar yes={failData?.yesPrice} no={failData?.noPrice} size="lg" />
                <div className="pt-4 border-t border-white/5 flex justify-between text-[10px] text-gray-500 font-bold uppercase">
                   <span>Liquidity: {formatUSDC(failData?.sigma)}</span>
                   <span>Vol: {formatUSDC(failData?.volume)}</span>
                </div>
              </div>
            </GlassCard>
          </div>
        </div>

        {/* Right Column: Trade Terminal */}
        <div className="space-y-6">
          <DIVEEvidenceCard proposal={proposal} />
          <GlassCard className="border border-brand/30 bg-brand/5 glow-brand sticky top-30">
            <div className="flex items-center space-x-3 mb-6">
              <TrendingUp size={20} className="text-brand" />
              <h3 className="text-xl font-heading font-bold">Trade Terminal</h3>
            </div>
            
            <div className="space-y-5">
              <div className="flex p-1 rounded-xl bg-white/5 border border-white/10">
                <button className="flex-1 py-2 text-sm font-bold rounded-lg bg-brand text-white shadow-lg">IF PASSES</button>
                <button className="flex-1 py-2 text-sm font-bold text-gray-500 hover:text-gray-300">IF FAILS</button>
              </div>

              <div className="grid grid-cols-2 gap-3">
                <button className="py-4 rounded-xl border-2 border-yes bg-yes/10 text-yes font-bold shadow-glow-yes">LONG YES</button>
                <button className="py-4 rounded-xl border-2 border-white/5 bg-white/5 text-gray-500 font-bold hover:border-gray-700 transition-all">LONG NO</button>
              </div>

              <div className="space-y-2">
                <label className="text-xs font-bold text-gray-500 uppercase ml-1">Investment (mUSDC)</label>
                <div className="relative">
                  <input type="number" placeholder="0.00" className="w-full bg-black/40 border border-white/10 rounded-xl px-4 py-4 text-xl font-heading font-bold focus:border-brand transition-all outline-none" />
                  <div className="absolute right-4 top-1/2 -translate-y-1/2 text-gray-500 font-bold">USDC</div>
                </div>
              </div>

              <div className="p-4 rounded-xl bg-white/5 border border-white/10 space-y-3">
                <div className="flex justify-between text-xs">
                  <span className="text-gray-500">Dynamic Fee</span>
                  <span className="text-gray-300">{(calculateDynamicFee(passData?.yesReserve || 0n, passData?.noReserve || 0n) * 100).toFixed(2)}%</span>
                </div>
                <div className="flex justify-between text-xs">
                  <span className="text-gray-500">Est. Payout</span>
                  <span className="text-brand font-bold">
                    {calculateExpectedOutput(amount, selectedPool === 'pass' ? passData : failData, isBuyYes).toFixed(2)} Shares
                  </span>
                </div>
              </div>

              <button className="w-full py-4 bg-brand text-white font-bold rounded-xl shadow-glow-brand hover:scale-[1.02] active:scale-[0.98] transition-all">
                PLACE ORDER
              </button>

              <p className="text-[10px] text-center text-gray-500 px-4">
                Trade on conditional markets to voice your opinion with capital.
              </p>
            </div>
          </GlassCard>

          {/* Dispute Control Section */}
          {(proposal.status === 6 || proposal.status === 7) && (
             <GlassCard className="border-l-4 border-l-no/50 bg-no/5">
                <div className="flex items-center space-x-3 mb-4">
                   <AlertCircle size={20} className="text-no" />
                   <h3 className="font-heading font-bold">Optimistic Dispute</h3>
                </div>
                <div className="space-y-4">
                   <p className="text-xs text-gray-400">
                      {proposal.status === 6 
                        ? "A resolution has been proposed. You can challenge it by posting a bond within the window."
                        : "This resolution is under dispute and awaiting final arbitration."}
                   </p>
                   {proposal.status === 6 ? (
                      <button 
                        onClick={handleChallenge}
                        className="w-full py-3 bg-no text-white font-bold rounded-xl shadow-lg hover:scale-105 transition-all text-xs"
                      >
                         CHALLENGE RESOLUTION
                      </button>
                   ) : (
                      <div className="grid grid-cols-2 gap-3">
                         <button onClick={() => handleArbitrate(true)} className="py-2 bg-yes/20 text-yes border border-yes/20 rounded-lg text-[10px] font-bold">SET PASS</button>
                         <button onClick={() => handleArbitrate(false)} className="py-2 bg-no/20 text-no border border-no/20 rounded-lg text-[10px] font-bold">SET FAIL</button>
                      </div>
                   )}
                </div>
             </GlassCard>
          )}

          <div className="flex items-center space-x-2 text-xs text-gray-500 px-2">
            <AlertCircle size={14} />
            <span>Resolution Oracle: Switchboard V3</span>
          </div>
        </div>
      </div>
    </div>
  );
}
