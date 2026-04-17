import React, { createContext, useContext, useMemo } from 'react';
import { Aptos, AptosConfig, Network } from "@aptos-labs/ts-sdk";
import { AptosWalletAdapterProvider } from "@aptos-labs/wallet-adapter-react";

const AptosContext = createContext(null);

export const useAptos = () => useContext(AptosContext);

export const AptosProvider = ({ children }) => {
  const config = useMemo(() => {
    const networkName = import.meta.env.VITE_APTOS_NETWORK?.toUpperCase() || "TESTNET";
    return new AptosConfig({ network: Network[networkName] || Network.TESTNET });
  }, []);
  const aptos = useMemo(() => new Aptos(config), [config]);

  // Modern wallet adapter handles major wallets (Petra, Martian, etc) natively
  return (
    <AptosContext.Provider value={{ aptos }}>
      <AptosWalletAdapterProvider 
        autoConnect={true}
        dappConfig={{ 
          network: Network[import.meta.env.VITE_APTOS_NETWORK?.toUpperCase() || "TESTNET"],
          googleClientId: import.meta.env.VITE_GOOGLE_CLIENT_ID || "703875323577-gn86f3i78i7j052u0hbt0b5ld55p731p.apps.googleusercontent.com" // Demo ID
        }}
      >
        {children}
      </AptosWalletAdapterProvider>
    </AptosContext.Provider>
  );
};
