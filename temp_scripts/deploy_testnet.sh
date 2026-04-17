#!/bin/bash

# Configuration
PROFILE=${1:-dev}
NETWORK=${2:-testnet}

echo "🚀 Starting Futarchy Protocol deployment..."
echo "🌐 Network: $NETWORK"
echo "👤 Profile: $PROFILE"

# 1. Check if aptos is installed
if ! command -v aptos &> /dev/null; then
    echo "❌ Error: aptos CLI is not installed."
    exit 1
fi

# 2. Get account address
ADDR=$(aptos config show-profiles --profile "$PROFILE" | grep -m 1 "account" | awk '{print $2}' | sed 's/"//g' | sed 's/,//g')
if [ -z "$ADDR" ]; then
    echo "❌ Error: Could not find account address for profile $PROFILE."
    exit 1
fi
echo "📍 Account: 0x$ADDR"

# 3. Compile first (Safety Check)
echo "⚗️  Compiling modules..."
aptos move compile --named-addresses "futarchy_addr=0x$ADDR"
if [ $? -ne 0 ]; then
    echo "❌ Compilation failed. Fix errors before deploying."
    exit 1
fi
echo "✅ Compilation successful."

# 4. Check & Fund Balance
echo "💰 Checking account balance..."
BALANCE=$(aptos account list --account "$ADDR" --profile "$PROFILE" 2>/dev/null | grep "aptos_framework::coin::CoinStore<0x1::aptos_coin::AptosCoin>" -A 2 | grep "value" | awk '{print $2}' | sed 's/"//g')

if [ -z "$BALANCE" ] || [ "$BALANCE" -lt 100000000 ]; then
    echo "🚰 Balance low ($BALANCE), requesting faucet..."
    aptos account fund-with-faucet --account "$ADDR" --profile "$PROFILE" --amount 100000000
    if [ $? -ne 0 ]; then
        echo "⚠️  Faucet failed. You might need to fund manually if deployment fails."
    else
        echo "✅ Faucet successful."
    fi
else
    echo "✅ Sufficient balance: $BALANCE octas"
fi

# 5. Publish
echo "🚀 Publishing modules to 0x$ADDR..."
aptos move publish \
    --profile "$PROFILE" \
    --named-addresses "futarchy_addr=0x$ADDR" \
    --assume-yes

if [ $? -eq 0 ]; then
    echo "✨ SUCCESS! Futarchy Protocol deployed to testnet."
else
    echo "❌ Deployment failed."
    exit 1
fi

echo "🎉 Process complete."
