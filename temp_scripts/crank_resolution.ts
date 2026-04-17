import { Aptos, AptosConfig, Network, Account, Ed25519PrivateKey } from "@aptos-labs/ts-sdk";
import { CrossbarClient } from "@switchboard-xyz/aptos-sdk";

/**
 * Crank Script for Futarchy Resolution
 * This script fetches a verifiable oracle result from Switchboard On-Demand
 * and submits it to the oracle_adapter.move contract.
 */
async function main() {
  const PROPOSAL_ADDRESS = process.env.PROPOSAL_ADDR;
  const AGGREGATOR_ADDRESS = process.env.AGGREGATOR_ADDR;
  const PRIVATE_KEY = process.env.PRIVATE_KEY;

  if (!PROPOSAL_ADDRESS || !AGGREGATOR_ADDRESS || !PRIVATE_KEY) {
    console.error("Missing environment variables: PROPOSAL_ADDR, AGGREGATOR_ADDR, PRIVATE_KEY");
    process.exit(1);
  }

  const config = new AptosConfig({ network: Network.TESTNET });
  const aptos = new Aptos(config);
  const operator = Account.fromPrivateKey(new Ed25519PrivateKey(PRIVATE_KEY));

  // Switchboard Crossbar Client (TEE network)
  const crossbar = new CrossbarClient("https://crossbar.switchboard.xyz");

  try {
    console.log(`Fetching oracle proof for aggregator ${AGGREGATOR_ADDRESS}...`);
    
    // 1. Fetch the signed update data from Switchboard TEEs
    const { updates } = await crossbar.fetchUpdates({
      aggregators: [AGGREGATOR_ADDRESS],
      chain: "aptos",
      network: "testnet"
    });

    console.log("Proof received. Submitting to Futarchy Protocol...");

    // 2. Submit to oracle_adapter::resolve_with_switchboard
    const transaction = await aptos.transaction.build.simple({
      sender: operator.accountAddress,
      data: {
        function: `${process.env.FUTARCHY_ADDR}::oracle_adapter::resolve_with_switchboard`,
        arguments: [
          PROPOSAL_ADDRESS,
          AGGREGATOR_ADDRESS,
          updates, // Vector of bytes
          600 // max staleness 10 min
        ],
      },
    });

    const pendingTx = await aptos.signAndSubmitTransaction({
      signer: operator,
      transaction,
    });

    await aptos.waitForTransaction({ transactionHash: pendingTx.hash });
    console.log(`Resolution Successful! Hash: ${pendingTx.hash}`);

  } catch (error) {
    console.error("Resolution failed:", error);
  }
}

main();
