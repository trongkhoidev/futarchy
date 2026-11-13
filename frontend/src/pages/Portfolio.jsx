import { StatCard, GlassCard, EmptyState } from '../components/ui';
import { History, Wallet, ArrowUpRight, TrendingUp } from 'lucide-react';
import { useUSDCBalance, usePosition } from '../hooks/useAptosBalance';
import { useStore } from '../stores/useStore';
import { formatUSDC, buildPayload } from '../lib/aptos';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { MODULE } from '../lib/constants';
import { toast } from 'sonner';
import ProposalPositionCard from '../components/ProposalPositionCard';

export default function Portfolio() {
  const { account, connected, signAndSubmitTransaction } = useWallet();
  const { proposals, marketData } = useStore();
  const { data: usdcBalance } = useUSDCBalance();

  const handleClaim = async () => {
    if (!connected) return toast.error("Connect wallet first");
    const id = toast.loading("Claiming testnet USDC...");
    try {
      const payload = buildPayload(`${MODULE.faucet}::claim`);
      await signAndSubmitTransaction({ sender: account.address, data: payload });
      toast.success("1,000 mUSDC claimed!", { id });
    } catch (e) {
      toast.error(e.message || "Claim failed", { id });
    }
  };

  const handleRedeem = async (proposalAddr, type = 'annulled') => {
     if (!connected) return toast.error("Connect wallet first");
     const id = toast.loading(`Redeeming tokens...`);
     try {
       // path: vault::redeem_annulled_tokens(proposal_addr)
       let func = `${MODULE.vault}::redeem_${type}_tokens`;
       if (type === 'winning') func = `${MODULE.vault}::redeem_winning_token`;
       
       const payload = buildPayload(func, [proposalAddr]);
       await signAndSubmitTransaction({ sender: account.address, data: payload });
       toast.success("Redemption successful!", { id });
     } catch (e) {
       toast.error(e.message || "Redemption failed", { id });
     }
  };
  // Simple calculation for portfolio view
  const usdcVal = Number(usdcBalance || 0n) / 1e6;
  const lockedVal = proposals.reduce((acc, p) => acc + 0, 0); // Logic for locked tokens could be added

  return (
    <div className="space-y-10">
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-6">
        <div>
          <h1 className="text-3xl font-heading font-bold mb-2">My Portfolio</h1>
          <p className="text-gray-400">Manage your conditional positions and USDC balance.</p>
        </div>
        <div className="flex items-center space-x-4">
          <div className="text-right">
            <p className="text-xs font-bold text-gray-500 uppercase mb-1">USDC Balance</p>
            <p className="text-3xl font-heading font-bold text-brand">{formatUSDC(usdcBalance)}</p>
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <StatCard label="Token Balances" value={formatUSDC(usdcBalance)} icon={Wallet} />
        <StatCard label="Locked in Markets" value="--" icon={History} />
      </div>

      <div className="space-y-6">
        <h2 className="text-2xl font-heading font-bold flex items-center space-x-3">
          <ArrowUpRight size={24} className="text-brand" />
          <span>Conditional Positions</span>
        </h2>
        
        <div className="grid grid-cols-1 gap-8">
          {proposals.length === 0 ? (
            <EmptyState 
              icon={History} 
              title="No Active Positions" 
              description="Trade on any proposal to see your conditional balances here." 
            />
          ) : (
            <div className="space-y-6">
              {proposals.map((proposal) => (
                <ProposalPositionCard 
                  key={proposal.address} 
                  proposal={proposal} 
                  onRedeem={handleRedeem}
                />
              ))}
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
