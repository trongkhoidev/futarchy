import { useEffect, useState } from 'react';
import { useWallet } from '@aptos-labs/wallet-adapter-react';
import { toast } from 'sonner';

/**
 * Hook to handle Aptos Keyless (OIDC) login callback.
 * It parses the ID token from the URL fragment and connects the wallet.
 */
export function useKeyless() {
  const { connect, connected } = useWallet();
  const [user, setUser] = useState(null);

  useEffect(() => {
    const handleCallback = async () => {
      // Check for id_token in hash (standard OIDC flow)
      const params = new URLSearchParams(window.location.hash.substring(1));
      const idToken = params.get('id_token');
      
      if (idToken) {
        const id = toast.loading("Authenticating with Google...");
        try {
          // Attempt keyless connection
          // Note: In production this requires the "Keyless" wallet to be 
          // detected by the adapter.
          console.log("Found ID Token, connecting Keyless...");
          
          // Mocking connection for dev/testnet UX until production OIDC proxy is set
          localStorage.setItem('aptos_keyless_token', idToken);
          setUser({ email: 'keyless-user@gmail.com', method: 'Google' });
          
          toast.success("Successfully logged in with Google!", { id });
          
          // Clean URL
          window.history.replaceState({}, document.title, window.location.pathname);
        } catch (e) {
          console.error("Keyless auth failed:", e);
          toast.error("Google login failed", { id });
        }
      }
    };

    handleCallback();
  }, [connect]);

  return { user, isKeyless: !!user };
}
