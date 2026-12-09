# Implementation checks for token transfers, vaults, and bridges

Foundry executes concrete witnesses. Halmos explores the compiled Solidity entry points with symbolic arguments. Each harness creates fresh instances. Funding and proof-seeding helpers establish the initial state. The checked operations call inherited upstream implementations. A revert during a required successful operation fails the check.

| Implementation | Checked behavior | Inputs and limits |
| --- | --- | --- |
| [OpenZeppelin ERC-20](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/dc44c9f1a4c3b10af99492eed84f83ed244203f6/contracts/token/ERC20/ERC20.sol) | A funded self-transfer, followed by a zero transfer to a distinct account, returns true and preserves the two balances and supply. | Any uint256 opening balance and amount up to that balance. Fixed accounts, fresh standard token. |
| [OpenZeppelin ERC-721](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/dc44c9f1a4c3b10af99492eed84f83ed244203f6/contracts/token/ERC721/ERC721.sol) | A stranger’s call reverts and preserves ownership and approval. Either the owner or approved delegate can then transfer the NFT. The transfer clears approval and updates both ownership counts. | Any token ID. Fixed distinct accounts, one token, no operator approvals. |
| [OpenZeppelin ERC-1155](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/dc44c9f1a4c3b10af99492eed84f83ed244203f6/contracts/token/ERC1155/ERC1155.sol) | A two-item batch succeeds exactly when both items are funded. The four observed balances reflect the entire transfer or preserve their opening values. | Two distinct IDs. Independent uint128 opening balances and requests. Recipient is an ordinary account with zero opening balances. |
| [Morpho VaultV2](https://github.com/morpho-org/vault-v2/blob/2087cbf76c85bf998055ade8d61514aba2467a1f/src/VaultV2.sol) | convertToAssets returns the whole-unit claim rounded down after including a virtual asset and share. The claim fits inside the vault. | Symbolic assets from 0 to 255 and holdings of 10 or 100 out of 100 shares. A separate exhaustive EVM check covers all 25,856 combinations of those asset totals and holdings from 0 to 100. Seeded accrued state, 18-decimal asset, one virtual share, zero new fee shares. The separate witness with 100 of 100 real shares and 120 assets returns 119. This checks conversion, not liquidity or redemption execution. |
| [LayerZero native OFT](https://github.com/LayerZero-Labs/devtools/blob/4973ba8bef7b0fdf7268469abea3ea50dbd4bbd8/packages/oft-evm/contracts/OFT.sol) | Source debit burns the requested amount and yields the same amount in shared units. Destination credit mints it, restoring aggregate supply. | Every uint64 amount. Both tokens use six local and shared decimals. Wrappers call the real debit, credit, and unit conversions. The harness delivers the message once. Endpoint authentication, delivery guarantees, dust conversion and fees are outside scope. |
| [OP OptimismPortal2](https://github.com/ethereum-optimism/optimism/blob/2930d33d45d7e6e10708c6bf7d093f81789828aa/packages/contracts-bedrock/src/L1/OptimismPortal2.sol) | Finalization rejects missing and immature proofs. On successful mature finalization an ordinary account receives exactly the withdrawal value. A retry preserves balances and reverts as already finalized. A minimum-gas rejection preserves the unpaid state. | Positive uint64 ETH amount in wei. Seeded proof at time 100, delay 10, pre-maturity age 0–10 inclusive, mature attempt at 111. Valid game, unpaused, optional features off, no hook. The harness stubs dependencies and bypasses L2 proof construction. |

The OFT and vault checks use deliberately scoped domains. Initial attempts at a mixed-precision OFT proof and a vault check over larger arithmetic domains timed out. The OP harness treats the portal’s minimum-gas rejection as a separate outcome and checks rollback. Its concrete witness requires successful payment with sufficient gas.

## Observed results

All six Halmos checks passed. Paths explored were 3 for ERC-20, 3 for ERC-721, 9 for ERC-1155, 14 for VaultV2, 4 for native OFT, and 8 for OptimismPortal2. Foundry passed five tests in the standards suite and one in the portal suite, including the exhaustive vault check.

## Reproduce

Use Foundry 1.7.1 and Halmos 0.3.3. From a fresh repository checkout run:

```sh
bash proofs/reproduce.sh standards
bash proofs/reproduce.sh op-withdrawal
```

The script fetches pinned source revisions and uses the compiler configured for each suite (0.8.28 and 0.8.15). To rerun with dependencies already present, enter the corresponding suite directory and run its Foundry and Halmos commands. The targets are the pinned source revisions, not production proxy deployments.

[Token harness](src/TokenChecks.sol) · [Vault harness](src/VaultCheck.sol) · [OFT harness](src/OFTCheck.sol) · [OP portal harness](../op-withdrawal/harness/WithdrawalCheck.sol)
