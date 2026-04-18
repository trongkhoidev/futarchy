import { useQuery } from '@tanstack/react-query';
import { useAptos } from '../context/AptosContext';
import { fetchMarketData } from '../lib/aptos';
import { useStore } from '../stores/useStore';
import { useEffect } from 'react';

/**
 * Hook for real-time market data (prices, reserves, volume) polling.
 */
export function useMarketData(poolAddress) {
  const { aptos } = useAptos();
  const setMarketData = useStore((state) => state.setMarketData);
  const demoMarketData = useStore((state) => state.demoMarketData);

  const query = useQuery({
    queryKey: ['market', poolAddress],
    queryFn: async () => {
      if (!aptos || !poolAddress) return null;
      
      // Handle demo addresses
      if (poolAddress.startsWith('0x_')) {
        return demoMarketData[poolAddress];
      }

      return await fetchMarketData(aptos, poolAddress);
    },
    refetchInterval: 5000, // Fast polling for prices (5s)
    enabled: !!aptos && !!poolAddress,
  });

  useEffect(() => {
    if (query.data && poolAddress) {
      setMarketData(poolAddress, query.data);
    }
  }, [query.data, poolAddress, setMarketData]);

  return query;
}

/**
 * Hook to poll all active pools in the store.
 */
export function useAllMarketsPolling() {
  const { aptos } = useAptos();
  const proposals = useStore((state) => state.proposals);
  const setMarketData = useStore((state) => state.setMarketData);
  const demoMarketData = useStore((state) => state.demoMarketData);

  useEffect(() => {
    if (!aptos || proposals.length === 0) return;

    const poll = async () => {
      proposals.forEach(async (p) => {
        // Poll Pass Market
        if (p.passMarketAddr.startsWith('0x_')) {
           setMarketData(p.passMarketAddr, demoMarketData[p.passMarketAddr]);
        } else {
           const data = await fetchMarketData(aptos, p.passMarketAddr);
           if (data) setMarketData(p.passMarketAddr, data);
        }

        // Poll Fail Market
        if (p.failMarketAddr.startsWith('0x_')) {
           setMarketData(p.failMarketAddr, demoMarketData[p.failMarketAddr]);
        } else {
           const data = await fetchMarketData(aptos, p.failMarketAddr);
           if (data) setMarketData(p.failMarketAddr, data);
        }
      });
    };

    const interval = setInterval(poll, 6000);
    poll(); // Initial call
    return () => clearInterval(interval);
  }, [aptos, proposals, setMarketData, demoMarketData]);
}
