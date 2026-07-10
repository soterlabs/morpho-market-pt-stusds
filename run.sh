#!/usr/bin/env bash
# Deploy the PT-sUSDS/USDS market, one on-chain action per step, checked in-script.
# Each step reads the prior step's address from deployments/<chainid>.<key>,
# so run them in order against the same chain.
#
#   RPC=<url> ACCOUNT=<keystore-name> ./run.sh
#
# ACCOUNT is a `cast wallet` keystore name; swap for --private-key/--ledger if you prefer.
set -euo pipefail

: "${RPC:?set RPC=<rpc-url>}"
: "${ACCOUNT:?set ACCOUNT=<cast keystore name>}"
mkdir -p deployments

for step in \
    "script/1_DeployPtOracle.s.sol:DeployPtOracle" \
    "script/2_DeployMorphoOracle.s.sol:DeployMorphoOracle" \
    "script/3_CreateMarket.s.sol:CreateMarket"; do
    echo ">>> $step"
    forge script "$step" --rpc-url "$RPC" --account "$ACCOUNT" --broadcast -vv
done
