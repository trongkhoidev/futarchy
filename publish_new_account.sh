#!/bin/bash

# Exit on error
set -e

echo "------------------------------------------------"
echo "🚀 STARTING NEW ACCOUNT DEPLOYMENT PROCESS"
echo "------------------------------------------------"

# Check if aptos CLI is installed
if ! command -v aptos &> /dev/null; then
    # Try common paths if not in PATH
    if [ -f "/opt/homebrew/bin/aptos" ]; then
        export PATH="/opt/homebrew/bin:$PATH"
    elif [ -f "/usr/local/bin/aptos" ]; then
        export PATH="/usr/local/bin:$PATH"
    else
        echo "❌ Error: 'aptos' command not found."
        echo "Please install it or ensure it is in your PATH."
        echo "Installation: curl -fsSL \"https://aptos.dev/scripts/install_cli.py\" | python3"
        exit 1
    fi
fi

# 1. Generate new key
echo "🔑 Generating new account keys..."
if ! aptos key generate --output-file current_key.txt --assume-yes &> /dev/null; then
    echo "❌ Error: 'aptos key generate' failed to execute."
    exit 1
fi

# 2. Extract Private Key
if grep -q "Private Key" current_key.txt; then
    # Traditional multi-line format
    PK=$(grep "Private Key" current_key.txt | sed 's/.*0x/0x/' | xargs)
else
    # Single line raw hex format
    PK=$(cat current_key.txt | xargs)
    # Ensure it starts with 0x if required
    [[ $PK != 0x* ]] && PK="0x$PK"
fi

if [ -z "$PK" ]; then
    echo "❌ Error: Failed to parse Private Key from current_key.txt."
    exit 1
fi

# 3. Initialize Aptos CLI profile early to derive the address
echo "⚙️ Initializing Aptos CLI profile (Testnet)..."
# Using --network custom to allow specifying faucet-url without CLI 'helpful' warnings/errors
aptos init --profile default --network custom \
    --rest-url https://fullnode.testnet.aptoslabs.com/v1 \
    --faucet-url https://faucet.testnet.aptoslabs.com \
    --private-key "$PK" --skip-faucet --assume-yes

# 4. Extract Address from the newly created profile
echo "🔍 Deriving account address..."
# Use tr to remove any trailing commas or spaces, and ensure 0x prefix
ADDR=$(aptos config show-profiles --profile default | grep "account" | head -n 1 | cut -d ':' -f 2 | tr -d ' ",' | xargs)
[[ $ADDR != 0x* ]] && ADDR="0x$ADDR"

if [ -z "$ADDR" ] || [ "$ADDR" == "0x" ]; then
    echo "❌ Error: Failed to derive address from Aptos profile."
    exit 1
fi

echo "✅ New Address: $ADDR"

# 5. Update Move.toml
echo "📝 Updating Move.toml with new address..."
# Use a cross-platform sed approach for macOS and Linux
if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' "s/futarchy_addr = \".*\"/futarchy_addr = \"$ADDR\"/" Move.toml
else
    sed -i "s/futarchy_addr = \".*\"/futarchy_addr = \"$ADDR\"/" Move.toml
fi

# 6. Fund account using Faucet
echo "🚰 Funding account from Faucet..."
if ! aptos account fund-with-faucet --profile default --faucet-url https://faucet.testnet.aptoslabs.com --amount 100000000; then
    echo "⚠️ Warning: Automated funding failed (the faucet might be down or rate-limited)."
    echo "🔗 Please fund the account manually: https://aptos.dev/network/faucet?address=$ADDR"
    echo "Press Enter to continue after funding, or Ctrl+C to abort."
    read -r
fi

# 5. Compile and Publish
echo "🏗️ Compiling and Publishing modules..."
aptos move publish --profile default --assume-yes

echo ""
echo "------------------------------------------------"
echo "✨ DEPLOYMENT COMPLETE"
echo "------------------------------------------------"
echo "📋 Account Details:"
echo "Address: $ADDR"
echo "Private Key: $PK"
echo "Network: Testnet"
echo "------------------------------------------------"

# Cleanup key file after printing
rm current_key.txt
