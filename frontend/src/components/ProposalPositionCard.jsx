import { GlassCard } from './ui';
import { usePosition } from '../hooks/useAptosBalance';
import { formatUSDC } from '../lib/aptos';
import { ArrowRightLeft, CheckCircle2, XCircle } from 'lucide-react';

export default function ProposalPositionCard({ proposal, onRedeem }) {
  // Fetch balances for all 4 tokens
  const { data: passPosition } = usePosition(proposal.tokens?.passYes, proposal.tokens?.passNo);
  const { data: failPosition } = usePosition(proposal.tokens?.failYes, proposal.tokens?.failNo);

  const status = proposal.status; // 1=Trading, 3=Resolved(Pass), 5=Rejected(Fail), 8=Finalized
  const isPassActive = status === 1 || status === 3 || status === 6 || status === 8;
  const isFailActive = status === 1 || status === 5 || status === 9; // Aborted/Rejected

  const hasBalance = (passPosition?.pass > 0n || passPosition?.fail > 0n || failPosition?.pass > 0n || failPosition?.fail > 0n);
  if (!hasBalance) return null;

  return (
    <GlassCard className="overflow-hidden border-l-4 border-l-brand relative">
      {/* Background Status Watermark */}
      <div className="absolute top-4 right-4 text-[40px] font-heading font-bold text-white/5 pointer-events-none select-none">
        {status === 3 || status === 8 ? 'PASS' : status === 5 || status === 9 ? 'FAIL' : 'TRADING'}
      </div>

      <div className="flex flex-col lg:flex-row gap-8">
        <div className="flex-1 space-y-4">
          <div>
            <h3 className="font-heading font-bold text-xl mb-1">{proposal.title || "Proposal Position"}</h3>
            <div className="flex items-center space-x-3">
               <span className="text-[10px] font-bold text-gray-500 uppercase tracking-widest">ID #{proposal.id}</span>
               <span className="text-[10px] font-bold text-brand uppercase tracking-widest flex items-center space-x-1">
                 <div className={`w-1.5 h-1.5 rounded-full ${status === 1 ? 'bg-yes animate-pulse' : 'bg-gray-500'}`} />
                 <span>{status === 1 ? 'Market Open' : 'Resolved'}</span>
               </span>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-4">
            {/* PASS Market Column */}
            <div className={`space-y-3 transition-opacity duration-500 ${!isPassActive ? 'grayscale opacity-30 cursor-not-allowed' : ''}`}>
              <div className="flex items-center justify-between">
                <div className="flex items-center space-x-2 text-[10px] font-bold text-yes uppercase tracking-widest">
                  <CheckCircle2 size={12} />
                  <span>Enactment Branch</span>
                </div>
                {!isPassActive && <span className="text-[8px] bg-white/10 px-1 rounded text-white font-bold">ANNULLED</span>}
              </div>
              <div className="grid grid-cols-1 gap-2">
                <div className="group relative p-3 rounded-xl bg-yes/5 border border-yes/10 hover:border-yes/30 transition-all">
                  <p className="text-[9px] font-bold text-gray-500 uppercase mb-1">Pass-YES (Price 1.0)</p>
                  <p className="text-lg font-heading font-bold text-yes">{formatUSDC(passPosition?.pass || 0n)}</p>
                  <div className="hidden group-hover:block absolute bottom-full left-0 mb-2 p-2 bg-black border border-white/10 rounded text-[9px] text-gray-400 w-40 z-10 shadow-2xl">
                    Redeemable for 1 USDC if Enacted & Goal Met.
                  </div>
                </div>
                <div className="p-3 rounded-xl bg-white/5 border border-white/5 opacity-50">
                  <p className="text-[9px] font-bold text-gray-500 uppercase mb-1">Pass-NO</p>
                  <p className="text-lg font-heading font-bold text-gray-400">{formatUSDC(passPosition?.fail || 0n)}</p>
                </div>
              </div>
            </div>

            {/* FAIL Market Column */}
            <div className={`space-y-3 transition-opacity duration-500 ${!isFailActive ? 'grayscale opacity-30 cursor-not-allowed' : ''}`}>
              <div className="flex items-center justify-between">
                <div className="flex items-center space-x-2 text-[10px] font-bold text-no uppercase tracking-widest">
                  <CheckCircle2 size={12} />
                  <span>Annulment Branch</span>
                </div>
                {!isFailActive && <span className="text-[8px] bg-white/10 px-1 rounded text-white font-bold">BURNED</span>}
              </div>
              <div className="grid grid-cols-1 gap-2">
                <div className="group relative p-3 rounded-xl bg-no/5 border border-no/10 hover:border-no/30 transition-all">
                  <p className="text-[9px] font-bold text-gray-500 uppercase mb-1">Fail-YES (Price 1.0)</p>
                  <p className="text-lg font-heading font-bold text-no">{formatUSDC(failPosition?.pass || 0n)}</p>
                  <div className="hidden group-hover:block absolute bottom-full left-0 mb-2 p-2 bg-black border border-white/10 rounded text-[9px] text-gray-400 w-40 z-10 shadow-2xl">
                    100% Refundable (minus 0.5% fee) if Enactment fails.
                  </div>
                </div>
                <div className="p-3 rounded-xl bg-white/5 border border-white/5 opacity-50">
                  <p className="text-[9px] font-bold text-gray-500 uppercase mb-1">Fail-NO</p>
                  <p className="text-lg font-heading font-bold text-gray-400">{formatUSDC(failPosition?.fail || 0n)}</p>
                </div>
              </div>
            </div>
          </div>
        </div>

        {/* Action Sidebar */}
        <div className="lg:w-64 p-5 rounded-2xl bg-white/[0.03] border border-white/5 flex flex-col justify-between">
          <div className="space-y-4">
            <div>
              <p className="text-[10px] font-bold text-gray-500 uppercase tracking-widest mb-1">Locked Collateral</p>
              <p className="text-2xl font-heading font-bold text-white">
                {formatUSDC((passPosition?.pass || 0n) + (failPosition?.pass || 0n))}
              </p>
            </div>
            
            <div className="py-3 border-y border-white/5 space-y-2">
               <div className="flex justify-between text-[10px]">
                  <span className="text-gray-500 uppercase font-bold text-[9px]">Potential Recovery</span>
                  <span className="text-yes font-bold">99.5% PRINCIPAL</span>
               </div>
               <div className="w-full h-1 bg-white/5 rounded-full overflow-hidden">
                  <div className="h-full bg-yes w-full" />
               </div>
               <p className="text-[8px] text-gray-600 leading-tight">
                 *A 0.5% protocol fee is applied on annulled branch redemptions.
               </p>
            </div>
          </div>

          <div className="space-y-3 mt-6">
            <button 
              onClick={() => onRedeem(proposal.address, 'winning')}
              className="w-full py-3 bg-brand text-white text-xs font-bold rounded-xl shadow-glow-brand hover:scale-[1.02] transition-all"
            >
              REDEEM WINNERS
            </button>
            <button 
              onClick={() => onRedeem(proposal.address, 'annulled')}
              className="w-full py-3 border border-white/10 text-gray-400 text-xs font-bold rounded-xl hover:bg-white/5 transition-all"
            >
              REFUND ANNULLED
            </button>
          </div>
        </div>
      </div>
    </GlassCard>
  );
}
