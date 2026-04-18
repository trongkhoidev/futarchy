import { useQuery } from '@tanstack/react-query';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { useAptos } from '../context/AptosContext';
import { USDC_METADATA } from '../lib/constants';

/**
 * Hook to fetch USDC balance for the connected wallet.
 * Targets the Fungible Asset USDC metadata address.
 */
export function useUSDCBalance() {
  const { account, connected } = useWallet();
  const { aptos } = useAptos();

  return useQuery({
    queryKey: ['balance', 'usdc', account?.address],
    queryFn: async () => {
      if (!connected || !account || !aptos) return 0n;

      try {
        const balance = await aptos.getFungibleAssetPrimaryStoreBalance({
          ownerAddress: account.address,
          fungibleAssetMetadataAddress: USDC_METADATA,
        });
        return BigInt(balance);
      } catch (e) {
        console.warn("USDC balance fetch failed:", e);
        return 0n;
      }
    },
    enabled: connected && !!account && !!aptos,
    refetchInterval: 15000,
  });
}

/**
 * Hook to fetch conditional token balances for a specific proposal.
 */
export function usePosition(passTokenAddr, failTokenAddr) {
  const { account, connected } = useWallet();
  const { aptos } = useAptos();

  return useQuery({
    queryKey: ['position', passTokenAddr, failTokenAddr, account?.address],
    queryFn: async () => {
      if (!connected || !account || !aptos) return { pass: 0n, fail: 0n };

      const [passBalance, failBalance] = await Promise.all([
        aptos.getFungibleAssetPrimaryStoreBalance({
          ownerAddress: account.address,
          fungibleAssetMetadataAddress: passTokenAddr,
        }).catch(() => 0),
        aptos.getFungibleAssetPrimaryStoreBalance({
          ownerAddress: account.address,
          fungibleAssetMetadataAddress: failTokenAddr,
        }).catch(() => 0),
      ]);

      return {
        pass: BigInt(passBalance),
        fail: BigInt(failBalance),
      };
    },
    enabled: connected && !!account && (!!passTokenAddr || !!failTokenAddr),
    refetchInterval: 15000,
  });
}
