# ERC-3009 replay protection in Circle FiatTokenV2

This case study compiles Circle’s [FiatTokenV2 entry point](https://github.com/CircleFin/stablecoin-evm/blob/fc85788bc7c23cefe3df1a757133048bfddadeaa/contracts/v2/FiatTokenV2.sol#L96) and [authorization implementation](https://github.com/CircleFin/stablecoin-evm/blob/fc85788bc7c23cefe3df1a757133048bfddadeaa/contracts/v2/EIP3009.sol). The [harness](src/Replay.sol) inherits the implementation and adds a balance setter for initial funding. Transfer, signature checking, nonce storage, and balance updates execute the upstream code.

## Property and scope

From a fresh unpaused instance, an approving ERC-1271 wallet sends any positive uint256 amount covered by its opening balance to a fixed distinct recipient with zero initial balance. The nonce ranges over all bytes32 values. The authorization window is (0, 200), the first submission is at time 100, and the second may occur at any timestamp from 100 through 199. Both calls submit identical calldata to the same contract, without resetting storage.

The first call must succeed, debit and credit the exact amount, and consume the nonce. The second must revert with the used-or-canceled authorization error, retaining both balances and the consumed nonce. Low-level calls let the harness assert success and inspect reverts. The witness starts with 25, sends 10 and retries with 15 still available.

The wallet fixture approves every digest. Signature authenticity, EOA signing, arbitrary initial storage, intervening calls, proxy configuration, other contract versions, and deployed bytecode are outside this result.

## Reproduce

Use Foundry 1.7.1, solc 0.6.12 and Halmos 0.3.3. Run from this directory in a fresh checkout. The dependency copies contain the pinned sources.

```sh
mkdir -p lib
deps=$(mktemp -d)
git clone https://github.com/CircleFin/stablecoin-evm.git "$deps/circle"
git -C "$deps/circle" checkout --detach fc85788bc7c23cefe3df1a757133048bfddadeaa
cp -R "$deps/circle"/contracts lib/circle
git clone https://github.com/OpenZeppelin/openzeppelin-contracts.git "$deps/oz"
git -C "$deps/oz" checkout --detach 8e0296096449d9b1cd7c5631e917330635244c37
cp -R "$deps/oz"/contracts lib/oz
forge test --match-test testConcreteWitness
halmos --contract ReplayTest --function checkReplay
```

Observed results: Foundry passed the concrete witness. Halmos passed the symbolic check with six explored paths and no reported bounds. As a sensitivity check, reversing the assertion about the second call made the symbolic check fail.
