import { motion } from 'framer-motion';

export function StatusBadge({ status, statusMap }) {
  const info = statusMap[status] || { label: 'Unknown', bg: 'bg-gray-500/10 text-gray-400 border-gray-500/20' };
  return (
    <span className={`inline-flex items-center space-x-1.5 px-2.5 py-0.5 rounded-md text-[10px] font-bold uppercase tracking-wider border ${info.bg}`}>
      <span className={`w-1.5 h-1.5 rounded-full bg-current ${status === 1 ? 'animate-pulse-dot' : ''}`} />
      <span>{info.label}</span>
    </span>
  );
}

export function ProbabilityBar({ yes, no, size = 'md' }) {
  const h = size === 'sm' ? 'h-1' : size === 'lg' ? 'h-3' : 'h-1.5';
  return (
    <div className={`prob-bar ${h} flex`}>
      <motion.div
        className={`prob-bar-fill bg-yes`}
        initial={{ width: 0 }}
        animate={{ width: `${yes}%` }}
        transition={{ duration: 0.6, ease: [0.4, 0, 0.2, 1] }}
      />
      <motion.div
        className={`prob-bar-fill bg-no`}
        initial={{ width: 0 }}
        animate={{ width: `${no}%` }}
        transition={{ duration: 0.6, ease: [0.4, 0, 0.2, 1], delay: 0.1 }}
      />
    </div>
  );
}

export function StatCard({ label, value, icon: Icon, trend, className = '' }) {
  return (
    <div className={`glass p-5 rounded-2xl ${className}`}>
      <div className="flex justify-between items-center mb-2">
        <span className="text-gray-400 text-xs font-semibold uppercase tracking-wider">{label}</span>
        {Icon && <Icon size={16} className="text-brand" />}
      </div>
      <div className="flex items-end justify-between">
        <p className="text-2xl font-heading font-bold">{value}</p>
        {trend && (
          <span className={`text-[10px] font-bold px-2 py-0.5 rounded-md ${
            trend.startsWith('+') ? 'bg-yes/10 text-yes' : trend === '0%' ? 'bg-white/5 text-gray-400' : 'bg-no/10 text-no'
          }`}>
            {trend}
          </span>
        )}
      </div>
    </div>
  );
}

export function GlassCard({ children, className = '', hover = false, onClick }) {
  return (
    <div onClick={onClick} className={`glass ${hover ? 'glass-hover cursor-pointer' : ''} p-6 rounded-2xl ${className}`}>
      {children}
    </div>
  );
}

export function Spinner({ size = 20, className = '' }) {
  return (
    <motion.div
      animate={{ rotate: 360 }}
      transition={{ repeat: Infinity, duration: 1, ease: 'linear' }}
      className={`inline-block border-2 border-white/20 border-t-white rounded-full ${className}`}
      style={{ width: size, height: size }}
    />
  );
}

export function EmptyState({ icon: Icon, title, description }) {
  return (
    <div className="flex flex-col items-center justify-center py-16 text-center">
      {Icon && <Icon size={40} className="text-gray-600 mb-4" />}
      <h3 className="text-lg font-heading font-semibold text-gray-400 mb-2">{title}</h3>
      {description && <p className="text-sm text-gray-500 max-w-sm">{description}</p>}
    </div>
  );
}
