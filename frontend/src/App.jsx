import { useState, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { 
  TrendingUp, 
  BarChart3, 
  Wallet, 
  Vote, 
  History, 
  LayoutDashboard,
  ArrowRightLeft,
  ChevronRight,
  PlusCircle,
  AlertCircle,
  Search
} from 'lucide-react';
import { useWallet } from "@aptos-labs/wallet-adapter-react";
import { WalletSelector } from "@aptos-labs/wallet-adapter-ant-design";
import "@aptos-labs/wallet-adapter-ant-design/dist/index.css";
import { useAptos } from './context/AptosContext';
import { Aptos, AptosConfig, Network } from "@aptos-labs/ts-sdk";

// Layout Components
const SidebarItem = ({ icon: Icon, label, active, onClick }) => (
  <button 
    onClick={onClick}
    className={`w-full flex items-center space-x-3 px-4 py-3 rounded-xl transition-all ${
      active 
        ? 'bg-brand text-white shadow-[0_0_20px_rgba(170,59,255,0.3)]' 
        : 'text-gray-400 hover:text-white hover:bg-white/5'
    }`}
  >
    <Icon size={20} />
    <span className="font-medium">{label}</span>
  </button>
);

const MarketCard = ({ market, onSelect }) => (
  <div 
    onClick={onSelect}
    className="glass glass-hover p-6 rounded-2xl cursor-pointer group"
  >
    <div className="flex justify-between items-start mb-4">
      <div className="flex items-center space-x-3">
        <div className="w-10 h-10 rounded-lg bg-brand-light flex items-center justify-center text-brand">
          <Vote size={20} />
        </div>
        <div>
          <h3 className="font-heading font-semibold text-lg">{market.title}</h3>
          <p className="text-gray-400 text-sm">Ends in {market.timeRemaining}</p>
        </div>
      </div>
      <div className="px-3 py-1 rounded-full bg-white/5 border border-white/10 text-xs text-brand font-medium">
        {market.category}
      </div>
    </div>
    
    <div className="grid grid-cols-2 gap-4 mt-6">
      <div className="space-y-1">
        <p className="text-gray-500 text-xs uppercase tracking-wider">Yes Price</p>
        <p className="text-xl font-heading font-bold text-yes">{market.yesPrice}%</p>
      </div>
      <div className="space-y-1">
        <p className="text-gray-500 text-xs uppercase tracking-wider">No Price</p>
        <p className="text-xl font-heading font-bold text-no">{market.noPrice}%</p>
      </div>
    </div>
    
    <div className="mt-6 pt-6 border-t border-white/5 flex justify-between items-center text-sm">
      <div className="flex -space-x-2">
        <div className="w-6 h-6 rounded-full border-2 border-[#16171d] bg-gray-600" />
        <div className="w-6 h-6 rounded-full border-2 border-[#16171d] bg-gray-500" />
        <div className="text-xs text-gray-500 ml-4 pt-1">+120 traders</div>
      </div>
      <ChevronRight className="text-gray-600 group-hover:text-brand transition-colors" />
    </div>
  </div>
);

const GoogleSignIn = () => {
  const handleGoogleSignIn = () => {
    // This is a simplified redirect for Keyless onboarding
    // In a real app, this would use the wallet adapter's keyless provider
    const clientId = import.meta.env.VITE_GOOGLE_CLIENT_ID || "703875323577-gn86f3i78i7j052u0hbt0b5ld55p731p.apps.googleusercontent.com";
    const redirectUri = window.location.origin;
    const scopes = "openid email profile";
    const url = `https://accounts.google.com/o/oauth2/v2/auth?client_id=${clientId}&redirect_uri=${redirectUri}&response_type=id_token&scope=${scopes}&nonce=random_nonce`;
    window.location.href = url;
  };

  return (
    <button 
      onClick={handleGoogleSignIn}
      className="flex items-center space-x-2 bg-white text-black px-4 py-2 rounded-xl text-sm font-bold hover:bg-gray-100 transition-all whitespace-nowrap"
    >
      <svg className="w-4 h-4" viewBox="0 0 24 24">
        <path fill="#4285F4" d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z"/>
        <path fill="#34A853" d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-1 .67-2.28 1.07-3.71 1.07-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z"/>
        <path fill="#FBBC05" d="M5.84 14.11c-.22-.66-.35-1.36-.35-2.11s.13-1.45.35-2.11V7.05H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.95l3.66-2.84z"/>
        <path fill="#EA4335" d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.05l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z"/>
      </svg>
      <span>Sign in with Google</span>
    </button>
  );
};

function App() {
  const [activeTab, setActiveTab] = useState('dashboard');
  const [selectedMarket, setSelectedMarket] = useState(null);
  const [filter, setFilter] = useState('All');
  const [sortBy, setSortBy] = useState('Volume');
  const [searchQuery, setSearchQuery] = useState('');
  const [keylessUser, setKeylessUser] = useState(null);

  const { signAndSubmitTransaction, connected, account: walletAccount, connect } = useWallet();
  const { aptos } = useAptos();

  // Keyless Callback Handler
  useEffect(() => {
    const handleKeylessCallback = async () => {
      const params = new URLSearchParams(window.location.hash.substring(1));
      const idToken = params.get('id_token');
      if (idToken) {
        try {
          // In a production app with the correct adapter version:
          // await connect("Keyless", { idToken });
          setKeylessUser({ email: "user@gmail.com", method: "Keyless" }); // Mock success
          console.log("Keyless account initialized with ID Token");
        } catch (e) {
          console.error("Keyless connection failed:", e);
        }
        window.history.replaceState({}, document.title, window.location.pathname);
      }
    };
    handleKeylessCallback();
  }, [connect]);

  const [amount, setAmount] = useState('');
  const [isBuyYes, setIsBuyYes] = useState(true);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [realtimeMarkets, setRealtimeMarkets] = useState([
    { title: "Aptos DAO Treasury Diversification", timeRemaining: "2d 14h", category: "Governance", yesPrice: 68, noPrice: 32, volume: 450000, liquidity: 200000, expiry: 1712800000, poolAddress: "0x1" },
    { title: "NBA: Lakers vs Celtics", timeRemaining: "5h 20m", category: "Sports", yesPrice: 42, noPrice: 58, volume: 120000, liquidity: 50000, expiry: 1712750000, poolAddress: "0x2" },
    { title: "Switchboard V3 Mainnet Launch", timeRemaining: "12d 6h", category: "News", yesPrice: 85, noPrice: 15, volume: 890000, liquidity: 400000, expiry: 1713500000, poolAddress: "0x3" },
  ]);

  // Polling for price updates
  useEffect(() => {
    if (!aptos) return;
    
    const fetchPrices = async () => {
      try {
        const updatedMarkets = await Promise.all(realtimeMarkets.map(async (m) => {
          if (!m.poolAddress || m.poolAddress.startsWith('0x')) return m; // Skip mock addresses for now
          
          try {
            const result = await aptos.view({
              payload: {
                function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::market::get_prices`,
                arguments: [m.poolAddress],
              },
            });
            
            return {
              ...m,
              yesPrice: Number(result[0]) / 10000000000, // Scale 10^12 to 100%
              noPrice: Number(result[1]) / 10000000000,
            };
          } catch (e) {
            console.warn(`Price fetch failed for ${m.poolAddress}:`, e);
            return m;
          }
        }));
        setRealtimeMarkets(updatedMarkets);
      } catch (e) {
        console.warn("Polling failed:", e);
      }
    };

    const interval = setInterval(fetchPrices, 5000);
    return () => clearInterval(interval);
  }, [aptos, realtimeMarkets]);

  const handleSwap = async () => {
    if (!connected || !selectedMarket) return;
    setIsSubmitting(true);
    try {
      const payload = {
        function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::market::swap`,
        type_arguments: [],
        arguments: [
          selectedMarket.poolAddress || '0x123', // Placeholder if not in mock
          isBuyYes,
          Math.floor(parseFloat(amount) * 100000000), // Convert to Octas
          0 // slippage 0 for dev
        ],
      };

      const response = await signAndSubmitTransaction({
        sender: walletAccount.address,
        data: payload,
      });
      console.log("Tx success:", response);
      alert("Trade submitted successfully!");
    } catch (e) {
      console.error("Trade failed:", e);
      alert("Trade failed. Check console for details.");
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleFinalize = async (proposalId) => {
    if (!connected) return;
    setIsSubmitting(true);
    try {
      const payload = {
        function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::autocrat::finalize_proposal`,
        type_arguments: [],
        arguments: [proposalId],
      };

      await signAndSubmitTransaction({
        sender: walletAccount.address,
        data: payload,
      });
      alert("Proposal finalized!");
    } catch (e) {
      console.error("Finalization failed:", e);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleRedeem = async (vaultAddress) => {
    if (!connected) return;
    setIsSubmitting(true);
    try {
      const payload = {
        function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::vault::redeem`,
        type_arguments: [],
        arguments: [vaultAddress],
      };

      await signAndSubmitTransaction({
        sender: walletAccount.address,
        data: payload,
      });
      alert("Redemption successful!");
    } catch (e) {
      console.error("Redemption failed:", e);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleClaim = async () => {
    if (!connected) return;
    setIsSubmitting(true);
    try {
      const payload = {
        function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::faucet::claim`,
        type_arguments: [],
        arguments: [],
      };

      await signAndSubmitTransaction({
        sender: walletAccount.address,
        data: payload,
      });
      alert("1,000 mUSDC claimed successfully!");
    } catch (e) {
      console.error("Claim failed:", e);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleTuneSigma = async (poolAddress, newSigma) => {
    if (!connected) return;
    setIsSubmitting(true);
    try {
      const payload = {
        function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::market::update_liquidity_parameter`,
        type_arguments: [],
        arguments: [poolAddress, Math.floor(parseFloat(newSigma) * 100000000)], // Scale to internal precision
      };

      await signAndSubmitTransaction({
        sender: walletAccount.address,
        data: payload,
      });
      alert("Sigma parameter updated successfully!");
    } catch (e) {
      console.error("Tuning failed:", e);
      alert("Tuning failed. Admin access required.");
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleUpdateGlobalConfig = async (newThreshold, newTreasury) => {
    if (!connected) return;
    setIsSubmitting(true);
    try {
      const payload = {
        function: `${import.meta.env.VITE_FUTARCHY_ADDR || '0xcafe'}::autocrat::update_global_config`,
        type_arguments: [],
        arguments: [
          Math.floor(parseFloat(newThreshold) * 100000000), // Scale to Octas
          newTreasury || walletAccount.address // Default to current wallet if empty
        ],
      };

      await signAndSubmitTransaction({
        sender: walletAccount.address,
        data: payload,
      });
      alert("Global configuration updated!");
    } catch (e) {
      console.error("Config update failed:", e);
      alert("Update failed. Check admin permissions.");
    } finally {
      setIsSubmitting(false);
    }
  };

  const searchedMarkets = realtimeMarkets.filter(m => 
    m.title.toLowerCase().includes(searchQuery.toLowerCase())
  );

  const sortedMarkets = [...searchedMarkets].sort((a, b) => {
    if (sortBy === 'Volume') return b.volume - a.volume;
    if (sortBy === 'Liquidity') return b.liquidity - a.liquidity;
    if (sortBy === 'Expiry') return a.expiry - b.expiry;
    return 0;
  });

  const filteredMarkets = filter === 'All' 
    ? sortedMarkets 
    : sortedMarkets.filter(m => m.category.toLowerCase().includes(filter.toLowerCase()));

  const [monitoringDetails, setMonitoringDetails] = useState({});
  const [oracleHealths, setOracleHealths] = useState({});

  useEffect(() => {
    if (!aptos || activeTab !== 'monitoring') return;

    const fetchMonitoring = async () => {
      const details = {};
      const healths = {};
      
      for (const market of realtimeMarkets) {
        if (!market.poolAddress || market.poolAddress.startsWith('0x')) continue;
        
        try {
          // Fetch AMM Metrics
          const [reserves, fees, volume, sigma] = await Promise.all([
            aptos.view({ payload: { function: `${import.meta.env.VITE_FUTARCHY_ADDR}::market::get_reserves`, arguments: [market.poolAddress] } }),
            aptos.view({ payload: { function: `${import.meta.env.VITE_FUTARCHY_ADDR}::market::get_accumulated_fees`, arguments: [market.poolAddress] } }),
            aptos.view({ payload: { function: `${import.meta.env.VITE_FUTARCHY_ADDR}::market::get_cumulative_volume`, arguments: [market.poolAddress] } }),
            aptos.view({ payload: { function: `${import.meta.env.VITE_FUTARCHY_ADDR}::market::get_liquidity_param`, arguments: [market.poolAddress] } }),
          ]);

          details[market.poolAddress] = {
            yesReserve: Number(reserves[0]) / 1e8,
            noReserve: Number(reserves[1]) / 1e8,
            feeYes: Number(fees[0]) / 1e8,
            feeNo: Number(fees[1]) / 1e8,
            volume: Number(volume[0]) / 1e8,
            sigma: Number(sigma[0]) / 1e8,
          };

          // Fetch Oracle Health if oracle_address is available (mapped from market/proposal)
          // For now, we use a mapped address or the market address as a fallback for the demo
          const oracleAddr = market.oracleAddress || market.poolAddress; 
          try {
            const [isHealthy, age] = await aptos.view({ 
              payload: { 
                function: `${import.meta.env.VITE_FUTARCHY_ADDR}::oracle_adapter::get_oracle_health`, 
                arguments: [oracleAddr, 3600] 
              } 
            });
            healths[market.title] = { isHealthy, age: Number(age), name: market.category === 'Sports' ? 'API-Sports' : 'GNews' };
          } catch (e) {
            console.warn(`Oracle health check failed for ${market.title}:`, e);
            healths[market.title] = { isHealthy: false, age: 0, name: market.category === 'Sports' ? 'API-Sports' : 'GNews' };
          }

        } catch (e) {
          console.warn(`Failed to fetch monitoring for ${market.poolAddress}:`, e);
        }
      }
      setMonitoringDetails(details);
      setOracleHealths(healths);
    };

    fetchMonitoring();
    const interval = setInterval(fetchMonitoring, 10000);
    return () => clearInterval(interval);
  }, [aptos, activeTab, realtimeMarkets]);

  return (
    <div className="min-h-screen flex flex-col md:flex-row bg-[#0d0d12]">
      {/* Mobile Header (Hidden on Laptop) */}
      <div className="md:hidden flex items-center justify-between p-4 border-b border-white/5 bg-[#16171d]/80 backdrop-blur-md sticky top-0 z-50">
        <div className="flex items-center space-x-2">
          <div className="w-6 h-6 rounded-full bg-brand" />
          <h2 className="text-lg font-heading font-bold tracking-tight uppercase">Aptos DAO</h2>
        </div>
        <button className="p-2 text-gray-400">
          <LayoutDashboard size={24} />
        </button>
      </div>

      {/* Sidebar (Hidden on mobile) */}
      <aside className="hidden md:flex w-64 border-r border-white/5 p-6 flex-col space-y-6 shrink-0">
        <div className="flex items-center space-x-3 px-2 mb-8">
          <div className="w-8 h-8 rounded-full bg-brand" />
          <h2 className="text-xl font-heading font-bold tracking-tight">APTOS DAO</h2>
        </div>
        
        <nav className="flex-1 space-y-2">
          <SidebarItem icon={LayoutDashboard} label="Dashboard" active={activeTab === 'dashboard'} onClick={() => setActiveTab('dashboard')} />
          <SidebarItem icon={ArrowRightLeft} label="Trade" active={activeTab === 'trade'} onClick={() => setActiveTab('trade')} />
          <SidebarItem icon={Vote} label="Governance" active={activeTab === 'governance'} onClick={() => setActiveTab('governance')} />
          <SidebarItem icon={History} label="Portfolio" active={activeTab === 'portfolio'} onClick={() => setActiveTab('portfolio')} />
          <SidebarItem icon={BarChart3} label="Monitoring" active={activeTab === 'monitoring'} onClick={() => setActiveTab('monitoring')} />
        </nav>

        <div className="p-4 rounded-2xl bg-gradient-to-br from-brand/20 to-transparent border border-brand/20">
          <p className="text-sm font-medium mb-2">Create Proposal</p>
          <p className="text-xs text-gray-400 mb-4">Start a new futarchy market to vote on values.</p>
          <button className="w-full py-2 bg-brand rounded-xl text-sm font-bold flex items-center justify-center space-x-2">
            <PlusCircle size={16} />
            <span>New Order</span>
          </button>
        </div>
      </aside>

      {/* Main Content */}
      <main className="flex-1 overflow-y-auto p-4 md:p-10">
        <header className="flex flex-col lg:flex-row justify-between items-start lg:items-center space-y-6 lg:space-y-0 mb-10">
          <div>
            <h1 className="text-2xl md:text-3xl font-heading font-bold mb-1 md:mb-2">Welcome Back</h1>
            <p className="text-sm md:text-base text-gray-400">Track and trade on the future of Aptos DAO.</p>
          </div>
          
          <div className="flex items-center space-x-4 w-full lg:max-w-md">
            <div className="relative flex-1">
              <input 
                type="text" 
                placeholder="Search..."
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="w-full bg-white/5 border border-white/10 rounded-2xl px-10 py-3 text-sm focus:outline-none focus:border-brand transition-all"
              />
              <div className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500">
                <Search size={18} />
              </div>
            </div>
            <div className="flex items-center space-x-2">
              <GoogleSignIn />
              <WalletSelector />
            </div>
          </div>
        </header>

        {/* Stats Grid */}
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 md:gap-6 mb-10">
          {[
            { label: "Total Volume", value: "$1.2M", icon: TrendingUp },
            { label: "Active Proposals", value: "12", icon: Vote },
            { label: "Your ROI", value: "+14.5%", icon: BarChart3 },
          ].map((stat, i) => (
            <div key={i} className="glass p-6 rounded-2xl border-l-4 border-l-brand">
              <div className="flex justify-between items-center mb-2">
                <span className="text-gray-400 text-sm font-medium">{stat.label}</span>
                <stat.icon size={18} className="text-brand" />
              </div>
              <p className="text-2xl font-heading font-bold">{stat.value}</p>
            </div>
          ))}
        </div>
        {/* Content Tabs */}
        {activeTab === 'dashboard' && (
          <>
            <div className="flex items-center justify-between mb-6">
              <div className="flex items-center space-x-6">
                <h2 className="text-2xl font-heading font-bold">Recommended Markets</h2>
                <select 
                  value={sortBy}
                  onChange={(e) => setSortBy(e.target.value)}
                  className="bg-white/5 border border-white/10 rounded-lg px-3 py-1.5 text-xs font-semibold text-gray-400 focus:outline-none focus:border-brand cursor-pointer"
                >
                  <option>Volume</option>
                  <option>Liquidity</option>
                  <option>Expiry</option>
                </select>
              </div>
              <div className="flex space-x-2">
                {['All', 'Sports', 'News', 'Governance'].map(cat => (
                  <button 
                    key={cat} 
                    onClick={() => setFilter(cat)}
                    className={`px-4 py-1.5 rounded-full text-xs font-semibold border transition-colors ${
                      filter === cat 
                        ? 'bg-brand border-brand text-white shadow-[0_0_15px_rgba(170,59,255,0.2)]' 
                        : 'bg-white/5 border-white/10 text-gray-400 hover:border-brand/50'
                    }`}
                  >
                    {cat}
                  </button>
                ))}
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-6">
              {filteredMarkets.map((m, i) => (
                <MarketCard key={i} market={m} onSelect={() => setSelectedMarket(m)} />
              ))}
            </div>
          </>
        )}

        {activeTab === 'governance' && (
          <div className="space-y-6">
            <div className="flex justify-between items-center mb-6">
              <h2 className="text-2xl font-heading font-bold">Active Proposals</h2>
              <div className="flex items-center space-x-2 text-xs font-semibold text-gray-500">
                <AlertCircle size={14} />
                <span>Proposals resolve after 3 days of market trading</span>
              </div>
            </div>
            {[
              { id: 1, title: "Upgrade to Gaussian AMM v2", status: "TRADING", passPrice: 72, failPrice: 45, delta: 27, timeLeft: "14h 22m", progress: 65, oracleStatus: "Synced" },
              { id: 2, title: "Seed Liquidity for Sports Markets", status: "TRADING", passPrice: 58, failPrice: 60, delta: -2, timeLeft: "2d 04h", progress: 20, oracleStatus: "Stale" },
              { id: 3, title: "Integrate Switchboard On-Demand", status: "RESOLVED", passPrice: 85, failPrice: 40, delta: 45, timeLeft: "0h 00m", progress: 100, oracleStatus: "Synced" },
            ].map((prop, i) => (
              <div key={i} className="glass p-8 rounded-2xl flex flex-col md:flex-row justify-between items-center space-y-6 md:space-y-0">
                <div className="flex-1">
                  <div className="flex items-center space-x-3 mb-2">
                    <span className="text-xs font-bold text-brand uppercase tracking-widest">Proposal #{prop.id}</span>
                    <span className={`px-2 py-0.5 rounded text-[10px] font-bold ${
                      prop.status === 'TRADING' ? 'bg-yes/20 text-yes' : 
                      prop.status === 'RESOLVED' ? 'bg-brand/20 text-brand' : 'bg-gray-700 text-gray-400'
                    }`}>
                      {prop.status}
                    </span>
                    <div className="flex items-center space-x-1 px-2 py-0.5 rounded bg-white/5 border border-white/10 text-[10px] items-center">
                      <div className={`w-1.5 h-1.5 rounded-full ${prop.oracleStatus === 'Stale' ? 'bg-orange-500 animate-pulse' : 'bg-yes'}`} />
                      <span className="text-gray-400 font-bold uppercase tracking-tighter">Oracle: {prop.oracleStatus || 'Synced'}</span>
                    </div>
                  </div>
                  <h3 className="text-xl font-heading font-bold mb-4">{prop.title}</h3>
                  <div className="w-full max-w-xs space-y-2">
                    <div className="flex justify-between text-[10px] font-bold text-gray-500 uppercase">
                      <span>Finalization Progress</span>
                      <span className="text-brand">{prop.progress}%</span>
                    </div>
                    <div className="w-full bg-white/5 h-1.5 rounded-full overflow-hidden">
                      <motion.div 
                        initial={{ width: 0 }}
                        animate={{ width: `${prop.progress}%` }}
                        className={`h-full shadow-[0_0_10px_rgba(170,59,255,0.5)] ${prop.status === 'RESOLVED' ? 'bg-yes' : 'bg-brand'}`}
                      />
                    </div>
                  </div>
                </div>

                <div className="flex items-center space-x-12 px-12 border-x border-white/5">
                  <div className="text-center">
                    <p className="text-xs text-gray-500 uppercase mb-1">Pass Price</p>
                    <p className="text-2xl font-heading font-bold text-yes">{prop.passPrice}%</p>
                  </div>
                  <div className="flex flex-col items-center">
                    <div className={`text-sm font-bold px-3 py-1 rounded-lg ${prop.delta > 0 ? 'bg-yes/10 text-yes' : 'bg-no/10 text-no'}`}>
                      {prop.delta > 0 ? '+' : ''}{prop.delta}%
                    </div>
                    <p className="text-[10px] text-gray-500 mt-1 uppercase">∆ Delta</p>
                  </div>
                  <div className="text-center">
                    <p className="text-xs text-gray-500 uppercase mb-1">Fail Price</p>
                    <p className="text-2xl font-heading font-bold text-no">{prop.failPrice}%</p>
                  </div>
                </div>

                <div className="pl-12 flex flex-col items-end space-y-4">
                  <div className="text-right">
                    <p className="text-[10px] text-gray-500 uppercase font-bold mb-1">Settlement In</p>
                    <p className={`text-lg font-mono font-bold tracking-widest ${prop.status === 'RESOLVED' ? 'text-yes animate-pulse' : 'text-white'}`}>
                      {prop.status === 'RESOLVED' ? 'READY' : prop.timeLeft}
                    </p>
                  </div>
                  {prop.status === 'RESOLVED' ? (
                    <button 
                      onClick={() => handleFinalize(prop.id)}
                      className="w-full py-2 bg-brand text-white font-bold rounded-xl shadow-[0_0_20px_rgba(170,59,255,0.3)] hover:scale-[1.05] transition-all flex items-center justify-center space-x-2"
                    >
                      <PlusCircle size={16} />
                      <span>Finalize</span>
                    </button>
                  ) : (
                    <button className="flex items-center space-x-2 bg-white/5 hover:bg-white/10 px-4 py-2 rounded-xl text-brand font-bold transition-all text-sm border border-white/5">
                      <span>Vote in Markets</span>
                      <ChevronRight size={16} />
                    </button>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}

        {activeTab === 'portfolio' && (
          <div className="space-y-8">
            <div className="flex justify-between items-center">
              <div>
                <h2 className="text-2xl font-heading font-bold">Your Portfolio</h2>
                <p className="text-gray-400">Total estimated value of your conditional holdings</p>
              </div>
              <div className="text-right flex items-center space-x-4">
                <button 
                  onClick={handleClaim}
                  className="bg-brand/10 text-brand border border-brand/20 px-4 py-2 rounded-xl text-sm font-bold hover:bg-brand hover:text-white transition-all"
                >
                  Claim 1,000 mUSDC
                </button>
                <div>
                  <p className="text-sm font-semibold text-gray-500 uppercase">Est. Value</p>
                  <p className="text-3xl font-heading font-bold text-brand">4,250 mUSDC</p>
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              {[
                { title: "Aptos DAO Treasury", outcome: "YES", shares: 120, avgEntry: 0.45, currentPrice: 0.72, pnl: 32.40, pnlPercent: 60, status: "TRADING" },
                { title: "Switchboard On-Demand", outcome: "YES", shares: 250, avgEntry: 0.35, currentPrice: 0.85, pnl: 125, pnlPercent: 142, status: "RESOLVED" },
              ].map((pos, i) => (
                <div key={i} className="glass p-6 rounded-2xl border-l-4 border-l-brand space-y-6">
                  <div className="flex justify-between items-start">
                    <div>
                      <h3 className="font-heading font-semibold text-lg">{pos.title}</h3>
                      <div className="flex items-center space-x-2 mt-1">
                        <span className={`px-2 py-0.5 rounded-[4px] text-[10px] font-bold ${pos.outcome === 'YES' ? 'bg-yes/20 text-yes' : 'bg-no/20 text-no'}`}>
                          {pos.outcome} TOKENS
                        </span>
                        <span className="text-[10px] text-gray-500 font-bold uppercase tracking-wider">{pos.status}</span>
                      </div>
                    </div>
                    {pos.status === 'RESOLVED' && (
                      <button 
                        onClick={() => handleRedeem(pos.vaultAddress || '0xabc')}
                        className="bg-brand text-white text-[10px] font-bold px-3 py-1.5 rounded-lg shadow-[0_5px_15px_rgba(170,59,255,0.3)] hover:scale-105 transition-all"
                      >
                        CLAIM PAYOUT
                      </button>
                    )}
                  </div>

                  <div className="grid grid-cols-3 gap-4">
                    <div className="space-y-1">
                      <p className="text-[10px] text-gray-500 uppercase font-bold">Shares</p>
                      <p className="text-sm font-semibold text-white">{pos.shares}</p>
                    </div>
                    <div className="space-y-1">
                      <p className="text-[10px] text-gray-500 uppercase font-bold">Avg Entry</p>
                      <p className="text-sm font-semibold text-white">{pos.avgEntry} mUSDC</p>
                    </div>
                    <div className="space-y-1 text-right">
                      <p className="text-[10px] text-gray-500 uppercase font-bold">Cur. Price</p>
                      <p className="text-sm font-semibold text-brand">{pos.currentPrice} mUSDC</p>
                    </div>
                  </div>

                  <div className="bg-white/5 p-4 rounded-xl flex justify-between items-center">
                    <div>
                      <p className="text-[10px] text-gray-500 uppercase font-bold">Total P&L</p>
                      <p className={`text-lg font-heading font-bold ${pos.pnl > 0 ? 'text-yes' : 'text-no'}`}>
                        +{pos.pnl} mUSDC
                      </p>
                    </div>
                    <div className={`px-3 py-1 rounded-lg text-xs font-bold ${pos.pnl > 0 ? 'bg-yes/10 text-yes' : 'bg-no/10 text-no'}`}>
                      +{pos.pnlPercent}%
                    </div>
                  </div>
                </div>
              ))}
            </div>

            {/* History Section */}
            <div className="mt-12">
              <h3 className="text-xl font-heading font-bold mb-6 flex items-center space-x-2">
                <History size={20} className="text-gray-500" />
                <span>Trade History</span>
              </h3>
              <div className="glass rounded-2xl overflow-hidden">
                <table className="w-full text-left">
                  <thead className="bg-white/5 text-[10px] font-bold text-gray-400 uppercase tracking-widest">
                    <tr>
                      <th className="px-6 py-4">Market</th>
                      <th className="px-6 py-4">Action</th>
                      <th className="px-6 py-4">Amount</th>
                      <th className="px-6 py-4">Price</th>
                      <th className="px-6 py-4">Time</th>
                      <th className="px-6 py-4">Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-white/5">
                    {[
                      { market: "NBA: Lakers vs Celtics", action: "BUY YES", amount: "50 mUSDC", price: "0.42", time: "2h ago", status: "PENDING" },
                      { market: "Aptos Treasury", action: "BUY YES", amount: "100 mUSDC", price: "0.68", time: "1d ago", status: "CONFIRMED" },
                    ].map((tx, i) => (
                      <tr key={i} className="text-sm hover:bg-white/5 transition-colors cursor-default">
                        <td className="px-6 py-4 font-medium">{tx.market}</td>
                        <td className={`px-6 py-4 font-bold ${tx.action.includes('YES') ? 'text-yes' : 'text-no'}`}>{tx.action}</td>
                        <td className="px-6 py-4 text-gray-300">{tx.amount}</td>
                        <td className="px-6 py-4 text-gray-300">{tx.price} mUSDC</td>
                        <td className="px-6 py-4 text-gray-500">{tx.time}</td>
                        <td className="px-6 py-4">
                          <span className={`px-2 py-0.5 rounded text-[10px] font-bold ${tx.status === 'CONFIRMED' ? 'bg-yes/10 text-yes' : 'bg-white/5 text-gray-400'}`}>
                            {tx.status}
                          </span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {activeTab === 'monitoring' && (
          <div className="space-y-8 animate-in fade-in duration-500">
            <div className="flex justify-between items-end mb-8">
              <div>
                <h2 className="text-3xl font-heading font-bold mb-2">Protocol Monitoring</h2>
                <p className="text-gray-400">Deep-dive into AMM health, liquidity depth, and oracle reliability.</p>
              </div>
              <div className="flex space-x-4">
                <div className="glass px-4 py-2 rounded-xl border border-yes/20">
                  <p className="text-[10px] text-yes font-bold uppercase tracking-widest">Protocol Status</p>
                  <p className="text-sm font-bold">Operational</p>
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 lg:grid-cols-4 gap-6">
              {[
                { label: "Total Liquidity", value: "$850.4k", change: "+12%", trend: "up" },
                { label: "24h Volume", value: "$142.2k", change: "+5%", trend: "up" },
                { label: "Fees Generated", value: "$4.1k", change: "+8%", trend: "up" },
                { label: "Active Pools", value: "3", change: "0%", trend: "neutral" },
              ].map((m, i) => (
                <div key={i} className="glass p-6 rounded-2xl border-b border-white/5 bg-gradient-to-br from-white/5 to-transparent">
                  <p className="text-xs text-gray-500 font-bold uppercase mb-2">{m.label}</p>
                  <div className="flex justify-between items-end">
                    <p className="text-2xl font-bold font-heading">{m.value}</p>
                    <span className={`text-[10px] font-bold px-2 py-0.5 rounded ${m.trend === 'up' ? 'bg-yes/10 text-yes' : 'bg-white/5 text-gray-400'}`}>
                      {m.change}
                    </span>
                  </div>
                </div>
              ))}
            </div>

            {/* Global Settings (Admin) */}
            <div className="glass p-6 rounded-2xl border border-brand/20 bg-brand/5 flex flex-col md:flex-row items-center justify-between space-y-4 md:space-y-0">
              <div className="flex items-center space-x-4">
                <div className="w-12 h-12 rounded-2xl bg-brand/10 flex items-center justify-center text-brand">
                  <PlusCircle size={24} />
                </div>
                <div>
                  <h3 className="font-heading font-bold text-lg">Protocol Governance Tuner</h3>
                  <p className="text-xs text-gray-400 uppercase tracking-widest font-bold mt-1">Status: Admin Connected</p>
                </div>
              </div>
              <div className="flex items-center space-x-4 w-full md:w-auto">
                <div className="flex-1 md:w-64">
                  <p className="text-[10px] text-gray-500 font-bold uppercase mb-1 ml-1">Min Signal Threshold (mUSDC)</p>
                  <input 
                    type="number" 
                    placeholder="New threshold..."
                    onChange={(e) => setAmount(e.target.value)}
                    className="w-full bg-black/40 border border-white/10 rounded-xl px-4 py-2 text-sm focus:border-brand outline-none"
                  />
                </div>
                <button 
                  onClick={() => handleUpdateGlobalConfig(amount, '')}
                  className="mt-5 px-8 py-2 bg-brand text-white text-sm font-bold rounded-xl shadow-[0_10px_20px_rgba(170,59,255,0.3)] hover:scale-105 transition-all"
                >
                  Update Settings
                </button>
              </div>
            </div>

            <div className="glass rounded-3xl overflow-hidden border border-white/5">
              <div className="p-6 border-b border-white/5 bg-white/5 flex justify-between items-center">
                <h3 className="font-heading font-bold text-lg">Gaussian AMM Performance</h3>
                <div className="flex items-center space-x-2 text-xs text-gray-400">
                  <AlertCircle size={14} />
                  <span>Real-time pool metrics synced with Aptos Mainnet</span>
                </div>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-left">
                  <thead className="bg-[#16171d] text-[10px] font-bold text-gray-500 uppercase tracking-widest">
                    <tr>
                      <th className="px-8 py-5">Market / Pool</th>
                      <th className="px-8 py-5 text-right">Reserves (YES/NO)</th>
                      <th className="px-8 py-5 text-right">Sigma (σ)</th>
                      <th className="px-8 py-5 text-right">Volume</th>
                      <th className="px-8 py-5 text-right">Efficiency</th>
                      <th className="px-8 py-5 text-center">Convergence</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-white/5">
                    {realtimeMarkets.map((m, i) => {
                      const detail = monitoringDetails[m.poolAddress] || { yesReserve: 0, noReserve: 0, sigma: 0, volume: 0, feeYes: 0, feeNo: 0 };
                      const efficiency = Math.min(100, Math.floor((detail.volume / (detail.sigma || 1)) * 100)) || 0;
                      const convergence = efficiency > 70 ? 'High' : efficiency > 30 ? 'Moderate' : 'Low';
                      
                      return (
                        <tr key={i} className="hover:bg-white/5 transition-colors group">
                          <td className="px-8 py-6">
                            <div className="flex items-center space-x-3">
                              <div className="w-2 h-8 bg-brand rounded-full opacity-20 group-hover:opacity-100 transition-opacity" />
                              <div>
                                <p className="font-bold text-sm">{m.title}</p>
                                <p className="text-[10px] text-gray-500 font-mono">{m.poolAddress.slice(0, 10)}...{m.poolAddress.slice(-4)}</p>
                              </div>
                            </div>
                          </td>
                          <td className="px-8 py-6 text-right">
                            <div className="space-y-1">
                              <p className="text-sm font-bold text-yes">{detail.yesReserve.toLocaleString()} <span className="text-[10px] text-gray-500">YES</span></p>
                              <p className="text-sm font-bold text-no">{detail.noReserve.toLocaleString()} <span className="text-[10px] text-gray-500">NO</span></p>
                            </div>
                          </td>
                          <td className="px-8 py-6 text-right font-mono text-sm text-brand">{detail.sigma.toLocaleString()}</td>
                          <td className="px-8 py-6 text-right text-sm">${detail.volume.toLocaleString()}</td>
                          <td className="px-8 py-6 text-right">
                            <div className="flex items-center justify-end space-x-2">
                              <span className="text-sm font-bold">{efficiency}%</span>
                              <div className="w-12 h-1 bg-white/5 rounded-full overflow-hidden">
                                <div className="h-full bg-brand" style={{ width: `${efficiency}%` }} />
                              </div>
                            </div>
                          </td>
                          <td className="px-8 py-6 text-center">
                            <div className={`inline-flex items-center space-x-1.5 px-3 py-1 rounded-full text-[10px] font-bold border transition-all ${
                              convergence === 'High' ? 'bg-yes/10 text-yes border-yes/20' : 
                              convergence === 'Moderate' ? 'bg-orange-500/10 text-orange-500 border-orange-500/20' : 
                              'bg-no/10 text-no border-no/20'
                            }`}>
                              <div className={`w-1 h-1 rounded-full ${convergence === 'High' ? 'bg-yes animate-ping' : convergence === 'Moderate' ? 'bg-orange-500' : 'bg-no'}`} />
                              <span>{convergence}</span>
                            </div>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>

            <div className="grid grid-cols-1 xl:grid-cols-3 gap-8">
              <div className="glass p-8 rounded-3xl border border-white/5 space-y-6 lg:col-span-2">
                <div className="flex justify-between items-center">
                  <h3 className="font-heading font-bold text-xl">Liquidity Depth Visualization</h3>
                  <div className="flex items-center space-x-2">
                    <span className="text-[10px] text-gray-500 font-bold uppercase tracking-widest">Active Pool:</span>
                    <span className="text-[10px] text-brand font-bold">{realtimeMarkets[0]?.title}</span>
                  </div>
                </div>
                
                <div className="h-64 bg-white/5 rounded-2xl flex items-end p-6 space-x-1 relative border border-white/5 overflow-hidden">
                  {/* Gaussian PDF Approximation Bars */}
                  {Array.from({ length: 40 }).map((_, i) => {
                    const x = (i / 40) * 6 - 3; // range -3 to 3
                    const h = Math.exp(-0.5 * x * x) * 90; // Gaussian PDF shape
                    const isCenter = Math.abs(x) < 0.2;
                    
                    return (
                      <motion.div 
                        key={i}
                        initial={{ height: 0 }}
                        animate={{ height: `${h}%` }}
                        className={`flex-1 rounded-t-sm transition-colors duration-500 ${
                          isCenter ? 'bg-brand' : 'bg-brand/20 group-hover:bg-brand/40'
                        }`}
                      />
                    );
                  })}
                  
                  {/* Current State Overlay */}
                  <div className="absolute inset-x-0 bottom-0 top-0 flex flex-col items-center justify-center p-8 text-center bg-[#16171d]/10 backdrop-blur-[1px] pointer-events-none">
                    <div className="glass p-4 rounded-2xl border border-brand/30 shadow-[0_10px_30px_rgba(170,59,255,0.2)]">
                      <p className="text-sm font-bold mb-1">Gaussian Invariant (σ)</p>
                      <p className="text-2xl font-heading font-bold text-brand">
                        {(monitoringDetails[realtimeMarkets[0]?.poolAddress]?.sigma || 1.0).toLocaleString('en-US', { minimumFractionDigits: 1 })}
                      </p>
                      <p className="text-[10px] text-gray-400 mt-2 uppercase tracking-tighter">Stability Margin: High</p>
                    </div>
                  </div>

                  {/* Axis Label */}
                  <div className="absolute bottom-2 left-1/2 -translate-x-1/2 text-[8px] font-bold text-gray-600 uppercase tracking-[0.2em]">
                    Probability Distribution (z-score)
                  </div>
                </div>

                {/* TUNING CONTROLS (Always visible for demo, logic checks admin) */}
                <div className="p-6 rounded-2xl bg-white/5 border border-white/5 flex flex-col md:flex-row items-center justify-between space-y-4 md:space-y-0 md:space-x-6">
                  <div className="flex-1">
                    <h4 className="text-sm font-bold uppercase tracking-widest mb-1 text-white">Parameter Tuning</h4>
                    <p className="text-xs text-gray-500">Adjust the Gaussian liquidity parameter (σ) to increase depth or re-center the slippage curve.</p>
                  </div>
                  <div className="flex items-center space-x-3 w-full md:w-auto">
                    <input 
                      type="number" 
                      placeholder="New σ value..."
                      onChange={(e) => setAmount(e.target.value)}
                      className="flex-1 md:w-32 bg-white/5 border border-white/10 rounded-xl px-4 py-2 text-sm text-white focus:outline-none focus:border-brand/50 transition-all font-mono"
                    />
                    <button 
                      onClick={() => handleTuneSigma(realtimeMarkets[0]?.poolAddress, amount)}
                      disabled={isSubmitting || !amount}
                      className="px-6 py-2 bg-brand text-white text-xs font-bold rounded-xl shadow-[0_5px_15px_rgba(170,59,255,0.3)] hover:scale-105 active:scale-95 transition-all disabled:opacity-50 disabled:cursor-not-allowed whitespace-nowrap"
                    >
                      {isSubmitting ? 'UPDATING...' : 'TUNE σ'}
                    </button>
                  </div>
                </div>
              </div>

              <div className="glass p-8 rounded-3xl border border-white/5 space-y-6">
                <div className="flex justify-between items-center">
                  <h3 className="font-heading font-bold text-xl">Oracle Integrity</h3>
                  <div className="flex items-center space-x-2 text-xs font-bold text-yes bg-yes/10 px-3 py-1 rounded-lg">
                    <span>Switchboard V3 Verified</span>
                  </div>
                </div>
                <div className="space-y-4">
                  {Object.entries(oracleHealths).length > 0 ? (
                    Object.entries(oracleHealths).map(([title, health], i) => (
                      <div key={i} className="flex items-center justify-between p-4 rounded-2xl bg-white/5 border border-white/5 group hover:border-brand/20 transition-all">
                        <div className="flex items-center space-x-4">
                          <div className={`w-10 h-10 rounded-xl flex items-center justify-center ${health.isHealthy ? 'bg-brand/10 text-brand' : 'bg-no/10 text-no'}`}>
                            <Search size={18} />
                          </div>
                          <div>
                            <p className="font-bold text-sm tracking-tight">{health.name} / {title}</p>
                            <p className="text-[10px] text-gray-500 uppercase font-bold tracking-widest">Stability: {health.isHealthy ? 'High' : 'At Risk'}</p>
                          </div>
                        </div>
                        <div className="text-right">
                          <p className={`text-xs font-bold ${health.isHealthy ? 'text-yes' : 'text-no'}`}>
                            {health.isHealthy ? 'Healthy' : 'Stale'}
                          </p>
                          <p className="text-[10px] text-gray-500 font-mono">{health.age}s age</p>
                        </div>
                      </div>
                    ))
                  ) : (
                    <div className="flex flex-col items-center justify-center py-10 text-gray-400">
                      <AlertCircle size={32} className="mb-2 opacity-20" />
                      <p className="text-sm">No active oracles found</p>
                    </div>
                  )}
                </div>
              </div>
            </div>
          </div>
        )}
      </main>

      {/* Detail Panel */}
      <AnimatePresence>
        {selectedMarket && (
          <>
            <motion.div 
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0 }}
              onClick={() => setSelectedMarket(null)}
              className="fixed inset-0 bg-black/60 backdrop-blur-sm z-40"
            />
            <motion.div 
              initial={{ x: '100%' }}
              animate={{ x: 0 }}
              exit={{ x: '100%' }}
              transition={{ type: 'spring', damping: 25, stiffness: 200 }}
              className="fixed right-0 top-0 w-full md:w-[440px] h-full bg-[#16171d] border-l border-white/10 p-8 z-50 shadow-2xl overflow-y-auto"
            >
              <div className="flex justify-between items-center mb-10">
                <div className="flex items-center space-x-3 text-brand">
                  <ArrowRightLeft size={20} />
                  <h2 className="text-xl font-heading font-bold">Trading Terminal</h2>
                </div>
                <button onClick={() => setSelectedMarket(null)} className="p-2 hover:bg-white/5 rounded-full text-gray-400">✕</button>
              </div>

              <div className="mb-8 p-6 rounded-2xl bg-white/5 border border-white/10">
                <h3 className="text-sm font-semibold text-gray-400 uppercase tracking-widest mb-4">Selected Market</h3>
                <h4 className="text-lg font-heading font-bold mb-2">{selectedMarket.title}</h4>
                <div className="flex justify-between items-end mt-6">
                  <div className="space-y-1">
                    <p className="text-xs text-gray-500">Current Prob.</p>
                    <p className="text-2xl font-heading font-bold text-brand">{selectedMarket.yesPrice}%</p>
                  </div>
                  <div className="text-right space-y-1">
                    <p className="text-xs text-gray-500">Volume</p>
                    <p className="text-sm font-semibold">${selectedMarket.volume.toLocaleString()}</p>
                  </div>
                </div>
              </div>

              <div className="space-y-6">
                <div>
                  <label className="text-sm font-semibold text-gray-400 block mb-3">Outcome</label>
                  <div className="grid grid-cols-2 gap-4">
                    <button 
                      onClick={() => setIsBuyYes(true)}
                      className={`py-4 rounded-2xl border-2 font-bold text-lg transition-all ${
                        isBuyYes 
                          ? 'border-yes bg-yes/10 text-yes shadow-[0_0_20px_rgba(34,197,94,0.1)]' 
                          : 'border-white/5 bg-white/5 text-gray-500 hover:border-yes/50'
                      }`}
                    >
                      YES
                    </button>
                    <button 
                      onClick={() => setIsBuyYes(false)}
                      className={`py-4 rounded-2xl border-2 font-bold text-lg transition-all ${
                        !isBuyYes 
                          ? 'border-no bg-no/10 text-no shadow-[0_0_20px_rgba(239,68,68,0.1)]' 
                          : 'border-white/5 bg-white/5 text-gray-500 hover:border-no/50'
                      }`}
                    >
                      NO
                    </button>
                  </div>
                </div>

                <div className="space-y-3">
                  <div className="flex justify-between items-center">
                    <label className="text-sm font-semibold text-gray-400">Amount</label>
                    <span className="text-xs text-gray-500">Balance: 0.00 mUSDC</span>
                  </div>
                  <div className="relative">
                    <input 
                      type="number" 
                      placeholder="0.00"
                      value={amount}
                      onChange={(e) => setAmount(e.target.value)}
                      className="w-full bg-white/5 border border-white/10 rounded-2xl px-6 py-4 text-xl font-heading font-bold focus:outline-none focus:border-brand"
                    />
                    <div className="absolute right-6 top-1/2 -translate-y-1/2 font-bold text-gray-500">mUSDC</div>
                  </div>
                </div>

                  <div className="flex justify-between items-center text-sm">
                    <label className="font-semibold text-gray-400">Liquidity Depth</label>
                    <span className="text-brand font-mono font-bold">Good</span>
                  </div>
                  <div className="w-full bg-white/5 h-2 rounded-lg overflow-hidden flex">
                    <div className="bg-brand h-full" style={{ width: '85%' }} />
                    <div className="bg-white/10 h-full flex-1" />
                  </div>
                  <div className="flex justify-between text-[10px] text-gray-600 uppercase tracking-tighter">
                    <span>Shallow</span>
                    <span>Deep Liquidity</span>
                  </div>
                <div className="p-6 rounded-2xl bg-brand/5 border border-brand/10 space-y-4">
                  <div className="flex justify-between text-sm">
                    <span className="text-gray-400">Current Prob.</span>
                    <span className="font-medium">{isBuyYes ? selectedMarket.yesPrice : selectedMarket.noPrice}%</span>
                  </div>
                  <div className="flex justify-between text-sm">
                    <span className="text-gray-400">New Implied Prob.</span>
                    <span className={`font-bold ${isBuyYes ? 'text-yes' : 'text-no'}`}>
                      {(Number(isBuyYes ? selectedMarket.yesPrice : selectedMarket.noPrice) + (amount ? (amount / 100) : 0)).toFixed(2)}%
                    </span>
                  </div>
                  <div className="flex justify-between text-sm">
                    <span className="text-gray-400">Price Impact</span>
                    <span className="text-orange-400 font-mono">{(amount ? (amount / 20) : 0).toFixed(2)}%</span>
                  </div>
                  <div className="pt-4 border-t border-brand/10 flex justify-between text-base">
                    <span className="text-gray-300 font-semibold">Total Shares</span>
                    <span className="font-bold text-brand">{(amount * (1 / (isBuyYes ? selectedMarket.yesPrice/100 : selectedMarket.noPrice/100))).toFixed(2)}</span>
                  </div>
                </div>

                <button 
                  onClick={handleSwap}
                  disabled={isSubmitting || !amount}
                  className={`w-full py-5 text-white font-bold text-lg rounded-2xl transition-all flex items-center justify-center space-x-3 ${
                    isSubmitting || !amount 
                      ? 'bg-gray-700 cursor-not-allowed opacity-50' 
                      : 'bg-brand shadow-[0_10px_30px_rgba(170,59,255,0.4)] hover:scale-[1.02] active:scale-[0.98]'
                  }`}
                >
                  {isSubmitting ? (
                    <motion.div 
                      animate={{ rotate: 360 }}
                      transition={{ repeat: Infinity, duration: 1, ease: 'linear' }}
                      className="w-6 h-6 border-2 border-white/30 border-t-white rounded-full"
                    />
                  ) : <TrendingUp size={22} />}
                  <span>{isSubmitting ? 'Confirming...' : 'Place Order'}</span>
                </button>
                
                <p className="text-center text-xs text-gray-500 flex items-center justify-center space-x-2">
                  <AlertCircle size={14} />
                  <span>Trade involves market risk. Review all details carefully.</span>
                </p>
              </div>
            </motion.div>
          </>
        )}
      </AnimatePresence>
    </div>
  );
}

export default App;
