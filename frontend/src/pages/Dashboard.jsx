import { TrendingUp, Vote, BarChart3 } from 'lucide-react';
import { StatCard, GlassCard, EmptyState } from '../components/ui';
import MarketCard from '../components/MarketCard';
import { useProposals } from '../hooks/useProposals';
import { useAllMarketsPolling } from '../hooks/useMarketData';
import { useStore } from '../stores/useStore';
import { formatUSDC } from '../lib/aptos';

export default function Dashboard() {
  const { data: onChainProposals, isLoading } = useProposals();
  useAllMarketsPolling(); // Start background polling for all markets
  
  const { proposals, marketData } = useStore();

  // Aggregate protocol stats
  const totalVolume = proposals.reduce((acc, p) => {
    const passVol = Number(marketData[p.passMarketAddr]?.volume || 0);
    const failVol = Number(marketData[p.failMarketAddr]?.volume || 0);
    return acc + passVol + failVol;
  }, 0);

  return (
    <div className="space-y-10">
      {/* Welcome Header */}
      <div>
        <h1 className="text-3xl font-heading font-bold mb-2">Market Overview</h1>
        <p className="text-gray-400">Track and trade on the future of Aptos DAO.</p>
      </div>

      {/* Stats Grid */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <StatCard label="Total Volume" value={formatUSDC(totalVolume)} icon={TrendingUp} trend="+0%" />
        <StatCard label="Active Proposals" value={proposals.filter(p => p.status === 1).length.toString()} icon={Vote} trend="0" />
        <StatCard label="Avg. Confidence" value="--" icon={BarChart3} trend="0%" />
      </div>

      {/* Recommended Markets */}
      <div className="space-y-6">
        <div className="flex items-center justify-between">
          <h2 className="text-2xl font-heading font-bold">Trading Markets</h2>
          <div className="flex space-x-2">
            {['All', 'Governance', 'Infrastructure', 'Grants'].map(cat => (
              <button 
                key={cat} 
                className="px-4 py-1.5 rounded-full text-xs font-semibold border bg-white/5 border-white/10 text-gray-400 hover:border-brand/50 transition-colors"
              >
                {cat}
              </button>
            ))}
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-6">
          {isLoading && proposals.length === 0 ? (
            Array.from({ length: 6 }).map((_, i) => (
              <div key={i} className="glass p-6 rounded-2xl h-64 animate-pulse bg-white/5" />
            ))
          ) : (
            proposals.map((proposal) => (
              <MarketCard 
                key={proposal.address} 
                proposal={proposal} 
                passData={marketData[proposal.passMarketAddr]}
                failData={marketData[proposal.failMarketAddr]}
              />
            ))
          )}
        </div>
      </div>
    </div>
  );
}
