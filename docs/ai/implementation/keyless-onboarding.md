# Implementation Guide: AIP-61 Keyless Onboarding

This guide outlines the technical implementation of Keyless accounts (OIDC-based) in the Aptos DAO Futarchy protocol.

## Overview
Keyless accounts allow users to sign in with their Google/OIDC account without managing mnemonics. The process involves generating an **Ephemeral Key Pair** (EKP) and proving that the user owns the OIDC account via a **Zero-Knowledge (ZK) Proof**.

## 1. Frontend Configuration
The `AptosWalletAdapterProvider` must be configured with a valid `googleClientId`.

```javascript
<AptosWalletAdapterProvider 
  autoConnect={true}
  dappConfig={{ 
    network: Network.TESTNET,
    googleClientId: import.meta.env.VITE_GOOGLE_CLIENT_ID
  }}
>
```

## 2. Authentication Flow
1.  **EKP Generation**: The frontend generates a temporary key pair (EKP) stored in local storage.
2.  **Redirect to OIDC**: The user is redirected to Google. A `nonce` is included in the login request, which is a hash of the EKP's public key.
3.  **Callback Processing**: Upon successful login, the URL fragment contains an `id_token`.
4.  **Proof Generation**: The `id_token` and the EKP private key are sent to a **Prover Service** to generate the Keyless account signature.

## 3. Callback Handling in `App.jsx`
The application listens for the `id_token` in the URL hash:

```javascript
useEffect(() => {
  const params = new URLSearchParams(window.location.hash.substring(1));
  const idToken = params.get('id_token');
  if (idToken) {
    // Connect using the keyless provider
    connect("Keyless", { idToken });
  }
}, [connect]);
```

## 4. Security Considerations
- **Nonces**: The `nonce` in the OIDC request must be bound to the ephemeral public key to prevent replay attacks.
- **Auditing**: Keyless accounts are audited on-chain via the `aptos_framework::keyless_account` module.
- **Recovery**: Users can always recover their account by logging back into the same OIDC provider.

## 5. Environment Variables
Ensure the following are set in `.env`:
- `VITE_GOOGLE_CLIENT_ID`: Your Google OAuth2 Client ID.
- `VITE_APTOS_NETWORK`: `testnet` or `mainnet`.
