import { EmptyState } from '../components/ui';
import { PlusCircle } from 'lucide-react';

export default function Create() {
  return (
    <div className="max-w-3xl mx-auto py-10">
      <EmptyState 
        icon={PlusCircle} 
        title="Create New Proposal" 
        description="Launch a new futarchy market to let the community decide on the future of the DAO. This feature is coming soon to the testnet interface." 
      />
    </div>
  );
}

export function Governance() {
   return (
    <div className="max-w-3xl mx-auto py-10">
      <EmptyState 
        icon={PlusCircle} 
        title="Governance & Veto" 
        description="Manage your GOV token delegations and signal vetoes on active proposals. This feature is currently in integration." 
      />
    </div>
  );
}
