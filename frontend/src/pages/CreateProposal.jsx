import { useState } from 'react';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { useNavigate } from 'react-router-dom';
import { PlusCircle, Info, Calculator, Zap } from 'lucide-react';
import { GlassCard } from '../components/ui';
import { buildPayload } from '../lib/aptos';
import { MODULE, ORACLE_ADAPTER_ADDR } from '../lib/constants';
import { toast } from 'sonner';

export default function CreateProposal() {
  const { connected, signAndSubmitTransaction, account } = useWallet();
  const navigate = useNavigate();
  const [isSubmitting, setIsSubmitting] = useState(false);

  // Form State
  const [formData, setFormData] = useState({
    description: '',
    successMetric: '',
    windowSeconds: 604800, // 7 days default
    initialCollateral: 100,
    sigma: 500000000,
  });

  const handleChange = (e) => {
    const { name, value } = e.target;
    setFormData(prev => ({ ...prev, [name]: value }));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    if (!connected) return toast.error("Connect wallet first");
    
    setIsSubmitting(true);
    const id = toast.loading("Publishing proposal to Aptos via DIVE...");

    try {
      // Autocrat V2 Signature: description, success_metric, collateral_meta, window, collateral, sigma, payload, oracle, yield, rate
      const payload = buildPayload(`${MODULE.autocrat}::submit_proposal`, [
        formData.description.slice(0, 200),
        formData.successMetric.slice(0, 500),
        import.meta.env.VITE_USDC_METADATA || "0x1", // Use configured USDC metadata
        formData.windowSeconds.toString(),
        (formData.initialCollateral * 1000000).toString(),
        formData.sigma.toString(),
        [], // execution_payload
        ORACLE_ADAPTER_ADDR, // AI Swarm Resolver
        false, // is_yield_bearing
        "1" // initial_exchange_rate 1:1
      ]);

      const result = await signAndSubmitTransaction({
        sender: account.address,
        data: payload,
      });

      toast.success("Proposal live! Redirecting...", { id });
      setTimeout(() => navigate('/'), 2000);
    } catch (err) {
      console.error(err);
      toast.error(err.message || "Failed to submit proposal", { id });
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="max-w-3xl mx-auto space-y-10 animate-in fade-in slide-in-from-bottom-6 duration-700">
      <div>
        <h1 className="text-3xl font-heading font-bold mb-2">Create New Proposal</h1>
        <p className="text-gray-400">Define a future worth betting on. Feed the market with a decision.</p>
      </div>

      <form onSubmit={handleSubmit} className="space-y-8">
        <GlassCard className="space-y-6">
          <div className="flex items-center space-x-2 text-brand text-xs font-bold uppercase tracking-widest mb-4">
            <Calculator size={14} />
            <span>Market Parameters</span>
          </div>

          <div className="space-y-2">
            <label className="text-sm font-semibold text-gray-400">Proposal Summary</label>
            <input 
              required
              name="description"
              value={formData.description}
              onChange={handleChange}
              placeholder="e.g., Upgrade Treasury Strategy to Yield-Aggregate"
              className="w-full bg-white/5 border border-white/10 rounded-xl px-4 py-3 focus:border-brand/50 outline-none transition-all"
            />
          </div>

          <div className="space-y-2">
            <label className="text-sm font-semibold text-gray-400">Success Metric (Criteria for Pass)</label>
            <textarea 
              required
              name="successMetric"
              value={formData.successMetric}
              onChange={handleChange}
              placeholder="e.g., Target metric > 5% annual yield achieved over 30 days."
              className="w-full h-32 bg-white/5 border border-white/10 rounded-xl px-4 py-3 focus:border-brand/50 outline-none transition-all resize-none"
            />
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            <div className="p-4 rounded-xl bg-brand/10 border border-brand/20 space-y-2">
              <label className="text-[10px] font-bold text-brand uppercase tracking-widest flex items-center space-x-2">
                <Zap size={14} />
                <span>Verification Method</span>
              </label>
              <div className="flex items-center justify-between">
                <span className="text-sm font-bold text-white">DIVE AI Swarm</span>
                <span className="text-[9px] bg-brand text-white px-1.5 py-0.5 rounded font-bold uppercase">Optimistic</span>
              </div>
              <p className="text-[10px] text-gray-500 leading-tight">
                An autonomous AI committee will research your success criteria and resolve the result.
              </p>
            </div>
            <div className="space-y-2">
              <label className="text-sm font-semibold text-gray-400">Trading Window (Seconds)</label>
              <input 
                type="number"
                name="windowSeconds"
                value={formData.windowSeconds}
                onChange={handleChange}
                className="w-full bg-white/5 border border-white/10 rounded-xl px-4 py-3 focus:border-brand/50 outline-none transition-all"
              />
            </div>
          </div>
        </GlassCard>

        <GlassCard className="border-l-4 border-l-brand bg-brand/5">
           <div className="flex items-center justify-between mb-4">
              <h3 className="text-sm font-bold uppercase tracking-widest text-brand flex items-center space-x-2">
                <Zap size={14} />
                <span>Initial Liquidity Funding</span>
              </h3>
              <div className="flex items-center space-x-1 text-[10px] text-gray-500 font-bold">
                <Info size={12} />
                <span>Listing Fee: 10 mUSDC included</span>
              </div>
           </div>

           <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div className="space-y-2">
                <label className="text-xs font-bold text-gray-500 uppercase">Initial Seed (mUSDC)</label>
                <input 
                  type="number"
                  name="initialCollateral"
                  value={formData.initialCollateral}
                  onChange={handleChange}
                  className="w-full bg-black/40 border border-white/10 rounded-xl px-4 py-3 focus:border-brand outline-none transition-all"
                />
              </div>
              <div className="space-y-2">
                <label className="text-xs font-bold text-gray-500 uppercase">Gaussian Sigma (σ)</label>
                <input 
                  type="number"
                  name="sigma"
                  value={formData.sigma}
                  onChange={handleChange}
                  className="w-full bg-black/40 border border-white/10 rounded-xl px-4 py-3 focus:border-brand outline-none transition-all"
                />
              </div>
           </div>
           
           <p className="text-[10px] text-gray-500 mt-6 leading-relaxed">
             By submitting, you agree to lock {formData.initialCollateral} mUSDC as bootstrap liquidity for the dual markets. 
             If the proposal is cancelled or aborted, funds become redeemable.
           </p>
        </GlassCard>

        <button 
          type="submit"
          disabled={isSubmitting || !connected}
          className="w-full py-5 bg-brand text-white font-bold rounded-2xl shadow-glow-brand hover:scale-[1.01] active:scale-[0.99] transition-all disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center space-x-3"
        >
          {isSubmitting ? (
            <div className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />
          ) : <PlusCircle size={22} />}
          <span>{isSubmitting ? "Finalizing Transaction..." : "Submit Proposal"}</span>
        </button>
      </form>
    </div>
  );
}
