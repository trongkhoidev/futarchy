import { NavLink, Outlet } from 'react-router-dom';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { WalletSelector } from '@aptos-labs/wallet-adapter-ant-design';
import '@aptos-labs/wallet-adapter-ant-design/dist/index.css';
import {
  LayoutDashboard,
  Vote,
  History,
  BarChart3,
  PlusCircle,
  Search,
  ArrowRightLeft,
  Menu,
  X,
} from 'lucide-react';
import { useState } from 'react';
import { Toaster } from 'sonner';
import { useKeyless } from '../hooks/useKeyless';

const navItems = [
  { to: '/', label: 'Dashboard', icon: LayoutDashboard },
  { to: '/governance', label: 'Governance', icon: Vote },
  { to: '/portfolio', label: 'Portfolio', icon: History },
  { to: '/monitoring', label: 'Monitoring', icon: BarChart3 },
];

function SidebarLink({ to, label, icon: Icon }) {
  return (
    <NavLink
      to={to}
      end={to === '/'}
      className={({ isActive }) =>
        `w-full flex items-center space-x-3 px-4 py-3 rounded-xl transition-all ${
          isActive
            ? 'bg-brand text-white shadow-[0_0_20px_rgba(170,59,255,0.3)]'
            : 'text-gray-400 hover:text-white hover:bg-white/5'
        }`
      }
    >
      <Icon size={20} />
      <span className="font-medium">{label}</span>
    </NavLink>
  );
}

function GoogleSignIn() {
  const handleGoogleSignIn = () => {
    const clientId = import.meta.env.VITE_GOOGLE_CLIENT_ID || '703875323577-gn86f3i78i7j052u0hbt0b5ld55p731p.apps.googleusercontent.com';
    const redirectUri = window.location.origin;
    const scopes = 'openid email profile';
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
}

export default function Layout() {
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const { connected } = useWallet();
  useKeyless();

  return (
    <div className="min-h-screen flex flex-col md:flex-row bg-surface-0">
      {/* Mobile Header */}
      <div className="md:hidden flex items-center justify-between p-4 border-b border-white/5 bg-surface-1/80 backdrop-blur-md sticky top-0 z-50">
        <div className="flex items-center space-x-2">
          <div className="w-7 h-7 rounded-lg bg-gradient-to-br from-brand to-brand-dark" />
          <h2 className="text-lg font-heading font-bold tracking-tight">FUTARCHY</h2>
        </div>
        <button onClick={() => setMobileMenuOpen(!mobileMenuOpen)} className="p-2 text-gray-400">
          {mobileMenuOpen ? <X size={24} /> : <Menu size={24} />}
        </button>
      </div>

      {/* Mobile Nav Drawer */}
      {mobileMenuOpen && (
        <div className="md:hidden absolute top-16 inset-x-0 z-40 bg-surface-1 border-b border-white/5 p-4 space-y-2">
          {navItems.map(item => (
            <div key={item.to} onClick={() => setMobileMenuOpen(false)}>
              <SidebarLink {...item} />
            </div>
          ))}
        </div>
      )}

      {/* Desktop Sidebar */}
      <aside className="hidden md:flex w-64 border-r border-white/5 p-6 flex-col space-y-6 shrink-0 sticky top-0 h-screen">
        <div className="flex items-center space-x-3 px-2 mb-6">
          <div className="w-9 h-9 rounded-xl bg-gradient-to-br from-brand to-brand-dark flex items-center justify-center">
            <ArrowRightLeft size={18} className="text-white" />
          </div>
          <div>
            <h2 className="text-lg font-heading font-bold tracking-tight">FUTARCHY</h2>
            <p className="text-[10px] text-gray-500 font-bold uppercase tracking-widest">Aptos Protocol</p>
          </div>
        </div>

        <nav className="flex-1 space-y-1.5">
          {navItems.map(item => (
            <SidebarLink key={item.to} {...item} />
          ))}
        </nav>

        <NavLink
          to="/create"
          className="block p-4 rounded-2xl bg-gradient-to-br from-brand/20 to-transparent border border-brand/20 hover:border-brand/40 transition-all group"
        >
          <p className="text-sm font-semibold mb-1 group-hover:text-brand transition-colors">Create Proposal</p>
          <p className="text-xs text-gray-400 mb-3">Start a new futarchy market.</p>
          <div className="w-full py-2 bg-brand rounded-xl text-sm font-bold flex items-center justify-center space-x-2 text-white shadow-[0_0_20px_rgba(170,59,255,0.2)] group-hover:shadow-[0_0_30px_rgba(170,59,255,0.4)] transition-all">
            <PlusCircle size={16} />
            <span>New Proposal</span>
          </div>
        </NavLink>

        {connected && (
          <div className="flex items-center space-x-2 px-2 py-2 rounded-xl bg-white/5 border border-white/5">
            <div className="w-2 h-2 rounded-full bg-yes animate-pulse-dot" />
            <span className="text-[10px] text-gray-400 font-bold uppercase tracking-wider">Connected</span>
          </div>
        )}
      </aside>

      {/* Main Content Area */}
      <main className="flex-1 overflow-y-auto">
        {/* Top Bar */}
        <header className="sticky top-0 z-30 bg-surface-0/80 backdrop-blur-xl border-b border-white/5 px-4 md:px-10 py-4">
          <div className="flex items-center justify-between">
            <div className="relative flex-1 max-w-md">
              <input
                type="text"
                placeholder="Search proposals..."
                className="w-full bg-white/5 border border-white/10 rounded-xl px-10 py-2.5 text-sm focus:outline-none focus:border-brand/50 transition-all placeholder:text-gray-600"
              />
              <Search size={16} className="absolute left-3.5 top-1/2 -translate-y-1/2 text-gray-500" />
            </div>
            <div className="flex items-center space-x-3 ml-4">
              {!connected && <GoogleSignIn />}
              <WalletSelector />
            </div>
          </div>
        </header>

        {/* Page Content */}
        <div className="p-4 md:p-8 lg:p-10">
          <Outlet />
        </div>
      </main>

      <Toaster
        theme="dark"
        position="bottom-right"
        toastOptions={{
          style: {
            background: '#16171d',
            border: '1px solid rgba(255,255,255,0.08)',
            color: '#e2e2e8',
          },
        }}
      />
    </div>
  );
}
