import { useNavigate } from 'react-router-dom';
import { motion } from 'framer-motion';
import { Vote, ChevronRight } from 'lucide-react';
import { ProbabilityBar, StatusBadge } from './ui';
import { PROPOSAL_STATUS } from '../lib/constants';
import { formatUSDC } from '../lib/aptos';

export default function MarketCard({ proposal, passData, failData }) {
  const navigate = useNavigate();
  
  const now = Date.now() / 1000;
  const timeLeft = Number(proposal.tradingWindowEnd || 0) - now;
  const timeStr = timeLeft > 0 
    ? `${Math.floor(timeLeft / 86400)}d ${Math.floor((timeLeft % 86400) / 3600)}h`
    : 'Ended';

  const passYes = passData?.yesPrice ?? 50;
  const passNo = passData?.noPrice ?? 50;
  const failYes = failData?.yesPrice ?? 50;

  const totalVolume = (passData?.volume || 0) + (failData?.volume || 0);
  const statusInfo = PROPOSAL_STATUS[proposal.status] || { label: 'Unknown', bg: 'bg-gray-500/10 text-gray-400' };

  // Calculate TWAP delta for "signal strength"
  const twapPassNum = Number(proposal.twapPass || 0n);
  const twapFailNum = Number(proposal.twapFail || 0n);
  const delta = twapPassNum > 0 || twapFailNum > 0
    ? ((twapPassNum - twapFailNum) / Math.max(twapPassNum + twapFailNum, 1) * 100).toFixed(0)
    : null;

  return (
    <motion.div
      onClick={() => navigate(`/proposal/${proposal.address}`)}
      className="glass glass-hover p-6 rounded-2xl cursor-pointer group relative overflow-hidden"
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.4 }}
      whileHover={{ scale: 1.01 }}
    >
      {/* Subtle gradient accent */}
      <div className="absolute inset-0 bg-gradient-to-br from-brand/5 via-transparent to-transparent opacity-0 group-hover:opacity-100 transition-opacity pointer-events-none" />

      <div className="relative z-10">
        {/* Header */}
        <div className="flex justify-between items-start mb-4">
          <div className="flex items-center space-x-3 flex-1 min-w-0">
            <div className="w-10 h-10 shrink-0 rounded-xl bg-brand/10 flex items-center justify-center text-brand">
              <Vote size={18} />
            </div>
            <div className="min-w-0">
              <h3 className="font-heading font-semibold text-base leading-tight truncate">{proposal.title || proposal.description}</h3>
              <p className="text-gray-500 text-xs mt-0.5">
                {timeStr === 'Ended' ? 'Trading Ended' : `Ends in ${timeStr}`}
              </p>
            </div>
          </div>
          <StatusBadge status={proposal.status} statusMap={PROPOSAL_STATUS} />
        </div>

        {/* Dual Market Prices */}
        <div className="grid grid-cols-2 gap-3 mt-5">
          <div className="p-3 rounded-xl bg-white/[0.02] border border-white/5">
            <p className="text-gray-500 text-[10px] uppercase tracking-wider font-bold mb-1.5">If Passes</p>
            <div className="flex items-baseline space-x-1">
              <span className="text-xl font-heading font-bold text-yes">{passYes.toFixed(1)}</span>
              <span className="text-[10px] text-gray-500">%</span>
            </div>
            <ProbabilityBar yes={passYes} no={passNo} size="sm" />
          </div>
          <div className="p-3 rounded-xl bg-white/[0.02] border border-white/5">
            <p className="text-gray-500 text-[10px] uppercase tracking-wider font-bold mb-1.5">If Fails</p>
            <div className="flex items-baseline space-x-1">
              <span className="text-xl font-heading font-bold text-no">{failYes.toFixed(1)}</span>
              <span className="text-[10px] text-gray-500">%</span>
            </div>
            <ProbabilityBar yes={failYes} no={100 - failYes} size="sm" />
          </div>
        </div>

        {/* Footer */}
        <div className="mt-5 pt-4 border-t border-white/5 flex justify-between items-center text-xs">
          <div className="flex items-center space-x-4">
            <div>
              <span className="text-gray-500">Vol </span>
              <span className="font-semibold text-gray-300">{formatUSDC(totalVolume)}</span>
            </div>
            {delta !== null && (
              <div className={`px-2 py-0.5 rounded-md text-[10px] font-bold ${
                Number(delta) > 0 ? 'bg-yes/10 text-yes' : Number(delta) < 0 ? 'bg-no/10 text-no' : 'bg-white/5 text-gray-400'
              }`}>
                {Number(delta) > 0 ? '+' : ''}{delta}% signal
              </div>
            )}
          </div>
          <ChevronRight size={16} className="text-gray-600 group-hover:text-brand transition-colors" />
        </div>
      </div>
    </motion.div>
  );
}
