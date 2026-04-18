import { Shield, ExternalLink, MessageSquareText, CheckCircle2 } from 'lucide-react';
import { GlassCard } from './ui';

/**
 * Professional DIVE Evidence Card for AI reasoning transparency.
 */
export default function DIVEEvidenceCard({ proposal }) {
  // Use status logic to determine what DIVE is doing
  const isResolved = proposal.status >= 3;
  const isPendingDispute = proposal.status === 6;

  if (proposal.status < 3 && proposal.status !== 6) {
    return (
      <GlassCard className="border-l-4 border-l-brand bg-brand/5">
        <div className="flex items-center justify-between mb-4">
          <div className="flex items-center space-x-2 text-brand">
            <MessageSquareText size={20} />
            <span className="font-heading font-bold uppercase tracking-widest text-sm">DIVE Intelligence</span>
          </div>
          <span className="text-[10px] bg-brand/20 text-brand px-2 py-0.5 rounded font-bold">MONITORING</span>
        </div>
        <p className="text-xs text-gray-400 leading-relaxed italic">
          "The DIVE swarm is currently monitoring off-chain news, APIs, and social signals. Reasoning will be published once the trading window closes."
        </p>
      </GlassCard>
    );
  }

  return (
    <GlassCard className={`border-l-4 ${isPendingDispute ? 'border-l-orange-500 bg-orange-500/5' : 'border-l-yes bg-yes/5'}`}>
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center space-x-2 text-white">
          <Shield size={20} className={isPendingDispute ? 'text-orange-500' : 'text-yes'} />
          <span className="font-heading font-bold uppercase tracking-widest text-sm">Swarm Analysis Report</span>
        </div>
        <div className="flex items-center space-x-2">
            <span className={`text-[10px] font-bold px-2 py-0.5 rounded uppercase ${isPendingDispute ? 'bg-orange-500/20 text-orange-500' : 'bg-yes/20 text-yes'}`}>
                {isPendingDispute ? 'PENDING DISPUTE' : 'CONSENSUS REACHED'}
            </span>
        </div>
      </div>

      <div className="space-y-4">
        <div className="p-4 rounded-xl bg-black/40 border border-white/5">
           <p className="text-sm text-gray-200 leading-relaxed font-medium mb-3">
             {proposal.resolutionResult ? 
               "Consensus: RESOLVED SUCCESS. The swarm confirmed the success criteria was met via 98.4% agent agreement." : 
               "Consensus: RESOLVED FAILED. The swarm found insufficient evidence/failure to meet success criteria."}
           </p>
           <div className="flex flex-wrap gap-2">
              <span className="text-[10px] bg-white/5 px-2 py-1 rounded text-gray-500 font-bold">50 Agents Polled</span>
              <span className="text-[10px] bg-white/5 px-2 py-1 rounded text-gray-500 font-bold">12 APIs Checked</span>
              <span className="text-[10px] bg-white/5 px-2 py-1 rounded text-gray-500 font-bold">Trust Score: 0.99</span>
           </div>
        </div>

        <div className="space-y-3">
            <h4 className="text-[10px] font-bold uppercase tracking-widest text-gray-500">Evidence Trail</h4>
            <a href="#" className="flex items-center justify-between p-3 rounded-lg bg-white/5 border border-white/5 hover:bg-white/10 transition-all group">
                <span className="text-xs text-gray-300">Detailed AI Discussion Log</span>
                <ExternalLink size={14} className="text-gray-500 group-hover:text-white" />
            </a>
            <a href="#" className="flex items-center justify-between p-3 rounded-lg bg-white/5 border border-white/5 hover:bg-white/10 transition-all group">
                <span className="text-xs text-gray-300">Swarm Verification URI (IPFS)</span>
                <ExternalLink size={14} className="text-gray-500 group-hover:text-white" />
            </a>
        </div>
        
        {isPendingDispute && (
            <div className="p-3 rounded-lg border border-orange-500/20 bg-orange-500/5 text-[10px] text-orange-500/80 leading-tight">
                An optimistic resolution has been pushed. If you disagree with this evidence, you may challenge it before the window closes.
            </div>
        )}
      </div>
    </GlassCard>
  );
}
