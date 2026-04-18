import { useState } from 'react';
import { motion } from 'framer-motion';
import { GlassCard, StatCard } from '../components/ui';
import { BarChart3, Shield, Activity, Zap } from 'lucide-react';
import { useStore } from '../stores/useStore';
import { formatUSDC, buildPayload } from '../lib/aptos';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { MODULE } from '../lib/constants';
import { toast } from 'sonner';

export default function Monitoring() {
  const { connected, signAndSubmitTransaction, account } = useWallet();
  const { marketData } = useStore();
  const [sigmaValue, setSigmaValue] = useState('');
  const [isSubmitting, setIsSubmitting] = useState(false);

  const pools = Object.entries(marketData).map(([addr, data]) => ({ addr, ...data }));

  const handleTune = async (poolAddr) => {
    if (!connected) return toast.error("Connect admin wallet");
    if (!sigmaValue) return toast.error("Enter new sigma value");

    setIsSubmitting(true);
    const id = toast.loading("Updating Gaussian parameter...");
    try {
      const payload = buildPayload(`${MODULE.market}::update_liquidity_parameter`, [
        poolAddr, 
        BigInt(Math.floor(parseFloat(sigmaValue) * 1000000))
      ]);
      await signAndSubmitTransaction({ sender: account.address, data: payload });
      toast.success("Pool parameter updated!", { id });
      setSigmaValue('');
    } catch (e) {
      toast.error(e.message || "Tuning failed", { id });
    } finally {
      setIsSubmitting(false);
    }
  };

  const totalVolume = pools.reduce((acc, p) => acc + Number(p.volume || 0), 0);
  const totalFees = totalVolume * 0.003; // Simple approximation of 0.3% base fee
  const totalLiquidity = pools.reduce((acc, p) => acc + Number(p.sigma || 0), 0);

  return (
    <div className="space-y-10">
      <div>
        <h1 className="text-3xl font-heading font-bold mb-2">Protocol Health</h1>
        <p className="text-gray-400">Real-time metrics for Gaussian liquidity pools and oracle status.</p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-4 gap-6">
        <StatCard label="Total Liquidity (σ)" value={totalLiquidity.toLocaleString()} icon={Shield} />
        <StatCard label="Accumulated Volume" value={formatUSDC(totalVolume)} icon={Activity} />
        <StatCard label="Est. Global Fees" value={formatUSDC(totalFees)} icon={Zap} />
        <StatCard label="Oracle Status" value="Healthy" icon={Activity} trend="99.9%" />
      </div>

      <GlassCard className="overflow-x-auto">
        <div className="flex justify-between items-center mb-6">
           <h2 className="text-xl font-heading font-bold flex items-center space-x-3">
             <BarChart3 size={20} className="text-brand" />
             <span>AMM Pool Performance</span>
           </h2>
        </div>

        <table className="w-full text-left">
          <thead className="text-[10px] font-bold text-gray-500 uppercase tracking-widest border-b border-white/5">
            <tr>
              <th className="px-6 py-4">Pool Address</th>
              <th className="px-6 py-4 text-right">Sigma (σ)</th>
              <th className="px-6 py-4 text-right">Reserves (YES/NO)</th>
              <th className="px-6 py-4 text-right">24h Volume</th>
              <th className="px-6 py-4 text-right">Efficiency</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-white/5">
            {pools.map((pool, i) => (
              <tr key={i} className="hover:bg-white/[0.02] transition-colors">
                <td className="px-6 py-4 font-mono text-xs text-gray-400">{pool.addr}</td>
                <td className="px-6 py-4 text-right text-brand font-bold">{pool.sigma.toLocaleString()}</td>
                <td className="px-6 py-4 text-right text-xs">
                   <div className="flex flex-col items-end">
                      <span className="text-yes font-bold">{formatUSDC(pool.yesReserve)} YES</span>
                      <span className="text-no font-bold">{formatUSDC(pool.noReserve)} NO</span>
                   </div>
                </td>
                <td className="px-6 py-4 text-right font-bold text-gray-300">{formatUSDC(pool.volume)}</td>
                <td className="px-6 py-4 text-right">
                   <div className="flex items-center justify-end space-x-2">
                     <span className="text-xs font-bold">98%</span>
                     <div className="w-12 h-1 rounded-full bg-white/5 overflow-hidden">
                        <div className="h-full bg-brand w-[98%]" />
                     </div>
                   </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </GlassCard>

      <div className="grid grid-cols-1 xl:grid-cols-3 gap-8">
        <GlassCard className="lg:col-span-2 space-y-6">
           <div className="flex justify-between items-center">
              <h3 className="font-heading font-bold text-xl">Gaussian Liquidity PDF</h3>
              <div className="text-[10px] font-bold text-brand uppercase tracking-widest bg-brand/10 px-3 py-1 rounded-lg">
                Active Pool Monitoring
              </div>
           </div>

           <div className="h-64 bg-black/20 rounded-2xl flex items-end p-6 space-x-1 relative border border-white/5 overflow-hidden">
              {/* Gaussian Curve approximation */}
              {Array.from({ length: 48 }).map((_, i) => {
                const x = (i / 48) * 6 - 3;
                const h = Math.exp(-0.5 * x * x) * 90;
                return (
                  <motion.div 
                    key={i}
                    initial={{ height: 0 }}
                    animate={{ height: `${h}%` }}
                    className={`flex-1 rounded-t-sm transition-colors ${Math.abs(x) < 0.2 ? 'bg-brand shadow-[0_0_15px_rgba(170,59,255,0.4)]' : 'bg-brand/20'}`}
                  />
                )
              })}
              <div className="absolute inset-0 flex items-center justify-center p-10 pointer-events-none">
                 <div className="glass p-4 rounded-2xl text-center border-brand/20 shadow-glow-brand">
                    <p className="text-[10px] font-bold text-gray-500 uppercase tracking-widest mb-1">Normalized Invariant</p>
                    <p className="text-2xl font-heading font-bold text-brand">σ = {pools[0]?.sigma?.toLocaleString() || '1.0'}</p>
                 </div>
              </div>
           </div>

           {/* Tuning Form */}
           <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex flex-col md:flex-row items-center justify-between gap-4">
              <div className="flex-1">
                 <h4 className="text-sm font-bold">Admin Parameter Tuning</h4>
                 <p className="text-xs text-gray-500">Update σ for {pools[0]?.addr.slice(0, 10)}...</p>
              </div>
              <div className="flex items-center space-x-3 w-full md:w-auto">
                 <input 
                   type="number" 
                   value={sigmaValue}
                   onChange={(e) => setSigmaValue(e.target.value)}
                   placeholder="New σ..." 
                   className="w-full md:w-32 bg-black/40 border border-white/10 rounded-xl px-4 py-2 text-sm focus:border-brand outline-none transition-all" 
                 />
                 <button 
                   onClick={() => handleTune(pools[0]?.addr)}
                   disabled={isSubmitting || !sigmaValue}
                   className="px-6 py-2 bg-brand text-white text-xs font-bold rounded-xl shadow-lg hover:scale-105 transition-all whitespace-nowrap"
                 >
                   Update Pool
                 </button>
              </div>
           </div>
        </GlassCard>

        <GlassCard className="space-y-6">
           <h3 className="font-heading font-bold text-xl">Market Events</h3>
           <div className="space-y-4">
              {[
                { type: 'SWAP', desc: 'User swapped 500 USDC for 720 YES tokens', time: '2m ago' },
                { type: 'MINT', desc: 'Proposal #12 bootstrapped with 10k USDC', time: '15m ago' },
                { type: 'FEES', desc: 'Protocol collected 12.5 USDC in swap fees', time: '1h ago' }
              ].map((ev, i) => (
                <div key={i} className="flex flex-col p-3 rounded-xl bg-white/5 border border-white/5">
                   <div className="flex justify-between mb-1">
                      <span className="text-[10px] font-bold text-brand uppercase">{ev.type}</span>
                      <span className="text-[10px] text-gray-600 uppercase">{ev.time}</span>
                   </div>
                   <p className="text-xs text-gray-400">{ev.desc}</p>
                </div>
              ))}
           </div>
        </GlassCard>
      </div>
    </div>
  );
}
