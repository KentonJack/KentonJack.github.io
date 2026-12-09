#!/usr/bin/env bash
# Usage: bash reproduce.sh standards   OR   bash reproduce.sh op-withdrawal
set -euo pipefail
cd "$(dirname "$0")/${1:?choose standards or op-withdrawal}"
deps=$(mktemp -d)
trap 'rm -rf "$deps"' EXIT
checkout() {
    git init -q "$deps/$1"
    git -C "$deps/$1" fetch -q --depth 1 "https://github.com/$2.git" "$3"
    git -C "$deps/$1" checkout -q --detach FETCH_HEAD
}
# Preserve any existing dependencies. Run in a fresh checkout.
mkdir lib
case "$1" in
standards)
    contracts='^(OFTCheck|TokenChecks|VaultCheck)$'
    solver=z3
    checkout oz OpenZeppelin/openzeppelin-contracts dc44c9f1a4c3b10af99492eed84f83ed244203f6
    checkout morpho morpho-org/vault-v2 2087cbf76c85bf998055ade8d61514aba2467a1f
    checkout lz LayerZero-Labs/devtools 4973ba8bef7b0fdf7268469abea3ea50dbd4bbd8
    cp -R "$deps/oz/contracts" lib/oz
    cp -R "$deps/morpho/src" lib/morpho
    cp -R "$deps/lz/packages/oft-evm" "$deps/lz/packages/oapp-evm" lib/
    for pkg in lz-evm-protocol-v2 lz-evm-messagelib-v2; do
        mkdir "lib/$pkg"
        curl -fsSL "https://registry.npmjs.org/@layerzerolabs/$pkg/-/$pkg-3.0.148.tgz" |
            tar -xz -C "lib/$pkg" --strip-components=1
    done
    ;;
op-withdrawal)
    contracts='^WithdrawalCheck$'
    solver=yices
    checkout op ethereum-optimism/optimism 2930d33d45d7e6e10708c6bf7d093f81789828aa
    bedrock=packages/contracts-bedrock
    for dep in openzeppelin-contracts solmate forge-std solady; do
        git -C "$deps/op" submodule update --init --depth 1 "$bedrock/lib/$dep"
    done
    upstream="$deps/op/$bedrock"
    cp -R "$upstream/src" "$upstream/interfaces" "$upstream/scripts" lib/
    cp -R "$upstream/lib/openzeppelin-contracts/contracts" lib/oz
    cp -R "$upstream/lib/solmate" "$upstream/lib/forge-std" "$upstream/lib/solady" lib/
    ;;
*) exit 2 ;;
esac
forge test --gas-limit 1000000000
halmos --match-contract "$contracts" --solver "$solver" --match-test '^check' --solver-timeout-assertion 60s
