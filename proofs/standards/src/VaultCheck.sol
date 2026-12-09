// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {VaultV2} from "morpho/VaultV2.sol";

contract Asset {
    function decimals() external pure returns (uint8) { return 18; }
    function balanceOf(address) external pure returns (uint256) { return 0; }
}
contract SeededVault is VaultV2 {
    constructor() VaultV2(msg.sender, address(new Asset())) {}
    function seed(uint128 assets, uint256 supply) external {
        firstTotalAssets = 1; // Pin the transaction's accrued state.
        _totalAssets = assets;
        totalSupply = supply;
    }
}
contract VaultCheck {
    SeededVault vault;
    function setUp() public { vault = new SeededVault(); }
    function checkVault(uint8 assets, bool fullOwnership) public {
        uint8 shares = fullOwnership ? 100 : 10;
        try this.runVault(assets, shares) {} catch { assert(false); }
    }
    function runVault(uint8 assets, uint8 shares) external {
        vault.seed(assets, 100);
        uint256 claim = vault.convertToAssets(shares);
        uint16 numerator = uint16(shares) * (uint16(assets) + 1);
        assert(claim == numerator / 101);
        assert(claim <= assets);
    }
    // Exhaust the finite domain directly on compiled EVM code.
    function testEverySmallVaultQuote() public {
        for (uint256 assets = 0; assets <= 255; ++assets) {
            vault.seed(uint128(assets), 100);
            for (uint256 shares = 0; shares <= 100; ++shares) {
                uint256 quote = vault.convertToAssets(shares);
                uint256 numerator = shares * (assets + 1);
                assert(quote * 101 <= numerator && numerator < (quote + 1) * 101);
                assert(quote <= assets);
            }
        }
    }

    function testVaultWitness() public {
        vault.seed(120, 100);
        assert(vault.convertToAssets(100) == 119);
    }
}
