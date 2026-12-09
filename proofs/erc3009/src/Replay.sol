// SPDX-License-Identifier: MIT
pragma solidity 0.6.12;

import {FiatTokenV2} from "circle/v2/FiatTokenV2.sol";

// The signer fixture accepts the supplied authorization through ERC-1271.
contract ApprovingWallet {
    function isValidSignature(bytes32, bytes calldata) external pure returns (bytes4) {
        return 0x1626ba7e;
    }
}

contract FundedToken is FiatTokenV2 {
    function fund(address holder, uint256 amount) external {
        _setBalance(holder, amount);
    }
}

interface Clock {
    function warp(uint256 timestamp) external;
}

contract ReplayTest {
    FundedToken token;
    ApprovingWallet wallet;
    address constant recipient = address(0xBEEF);
    Clock constant clock = Clock(address(uint160(uint256(keccak256("hevm cheat code")))));

    function setUp() public {
        token = new FundedToken();
        wallet = new ApprovingWallet();
        clock.warp(100);
    }

    // Halmos detects Panic(1). Native Solidity 0.6 assert emits INVALID instead.
    function verify(bool condition) internal pure {
        if (!condition) {
            assembly {
                mstore(0, 0x4e487b71)
                mstore(32, 1)
                revert(28, 36)
            }
        }
    }

    function testConcreteWitness() public {
        checkReplay(10, 25, bytes32(uint256(7)), 150);
    }

    function checkReplay(uint256 amount, uint256 openingBalance, bytes32 nonce, uint256 retryTime) public {
        require(amount > 0 && amount <= openingBalance);
        require(retryTime >= 100 && retryTime < 200);
        address owner = address(wallet);
        token.fund(owner, openingBalance);
        bytes memory request = abi.encodeWithSelector(
            token.transferWithAuthorization.selector, owner, recipient,
            uint256(amount), uint256(0), uint256(200), nonce,
            uint8(27), bytes32(0), bytes32(0)
        );
        (bool first,) = address(token).call(request);
        verify(first);
        verify(token.balanceOf(owner) == openingBalance - amount && token.balanceOf(recipient) == amount);
        verify(token.authorizationState(owner, nonce));

        clock.warp(retryTime);
        (bool second, bytes memory reason) = address(token).call(request);
        verify(!second);
        verify(keccak256(reason) == keccak256(abi.encodeWithSignature(
            "Error(string)", "FiatTokenV2: authorization is used or canceled"
        )));
        verify(token.balanceOf(owner) == openingBalance - amount && token.balanceOf(recipient) == amount);
        verify(token.authorizationState(owner, nonce));
    }
}
