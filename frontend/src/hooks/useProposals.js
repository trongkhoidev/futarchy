import { useQuery } from '@tanstack/react-query';
import { useAptos } from '../context/AptosContext';
import { MODULE } from '../lib/constants';
import { fetchProposalData } from '../lib/aptos';
import { useStore } from '../stores/useStore';
import { useEffect } from 'react';

/**
 * Hook to fetch and manage the list of proposals.
 * Uses a hybrid approach: fetches global next_proposal_id, 
 * then fetches data for each proposal.
 */
export function useProposals() {
  const { aptos } = useAptos();
  const setProposals = useStore((state) => state.setProposals);

  const query = useQuery({
    queryKey: ['proposals'],
    queryFn: async () => {
      if (!aptos) return [];

      try {
        // 1. Fetch all ProposalCreated events to discover addresses
        const events = await aptos.getModuleEventsByStruct({
          eventStruct: `${MODULE.autocrat}::ProposalCreatedEvent`,
          options: {
            orderBy: [{ transaction_block_height: "desc" }],
            limit: 50,
          },
        });

        if (events.length === 0) return [];

        // 2. Map event data to addresses and fetch full state
        const proposalAddresses = events.map(ev => ev.data.proposal_address);
        
        const proposals = await Promise.all(
          proposalAddresses.map(async (addr) => {
            const data = await fetchProposalData(aptos, addr);
            // Include some event info like description if needed, or fetch from chain
            return data;
          })
        );

        return proposals.filter(p => p !== null);
      } catch (e) {
        console.error("Discovery error:", e);
        return [];
      }
    },
    refetchInterval: 15000,
    enabled: !!aptos,
  });

  // Sync with Zustand store
  useEffect(() => {
    if (query.data) {
      setProposals(query.data);
    }
  }, [query.data, setProposals]);

  return query;
}
