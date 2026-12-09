// SPDX-License-Identifier: MIT
pragma solidity 0.8.15;

import {OptimismPortal2, ISystemConfig, IETHLockbox, IAnchorStateRegistry, IDisputeGame, Constants, Types, Hashing} from "src/L1/OptimismPortal2.sol";

interface Vm {
    function warp(uint256) external;
    function deal(address, uint256) external;
}
contract Dependencies {
    function paused() external pure returns (bool) { return false; }
    function isFeatureEnabled(bytes32) external pure returns (bool) { return false; }
    function createdAt() external pure returns (uint64) { return 99; }
    function isGameClaimValid(IDisputeGame) external pure returns (bool) { return true; }
}

contract SeededPortal is OptimismPortal2 {
    constructor() OptimismPortal2(1, 100) {
        address deps = address(new Dependencies());
        systemConfig = ISystemConfig(deps);
        ethLockbox = IETHLockbox(deps);
        anchorStateRegistry = IAnchorStateRegistry(deps);
        l2Sender = Constants.DEFAULT_L2_SENDER;
        proofMaturityDelaySeconds = 10;
    }
    function seedProof(bytes32 hash,address submitter) external {
        provenWithdrawals[hash][submitter] = ProvenWithdrawal(IDisputeGame(address(anchorStateRegistry)), 100);
    }
}
contract WithdrawalCheck {
    SeededPortal portal;
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant target = address(0xBEEF);
    function setUp() public { portal = new SeededPortal(); }
    function checkWithdrawal(uint64 value, uint8 elapsed) public {
        require(value > 0 && elapsed <= 10);
        try this.runWithdrawal(value, elapsed) {} catch { assert(false); }
    }
    function runWithdrawal(uint64 value, uint8 elapsed) external {
        Types.WithdrawalTransaction memory w = Types.WithdrawalTransaction(1,address(0xA11CE),target,value,0,"");
        bytes32 hash = Hashing.hashWithdrawal(w);
        bytes memory request = abi.encodeCall(portal.finalizeWithdrawalTransactionExternalProof,(w,address(this)));
        vm.deal(address(portal), 2 * uint256(value));
        vm.deal(target, 0);
        vm.warp(100 + uint256(elapsed));
        expectReject(request, OptimismPortal2.OptimismPortal_Unproven.selector);
        portal.seedProof(hash,address(this));
        expectReject(request, OptimismPortal2.OptimismPortal_ProofNotOldEnough.selector);
        assert(target.balance == 0 && !portal.finalizedWithdrawals(hash));
        vm.warp(111);
        (bool completed, bytes memory reason) = address(portal).call(request);
        if (!completed) {
            assert(keccak256(reason) == keccak256(abi.encodeWithSignature("Error(string)", "SafeCall: Not enough gas")));
            assert(!portal.finalizedWithdrawals(hash) && target.balance == 0);
            return;
        }
        assert(target.balance == value && portal.finalizedWithdrawals(hash));
        expectReject(request, OptimismPortal2.OptimismPortal_AlreadyFinalized.selector);
        assert(target.balance == value && address(portal).balance == value);
    }
    function expectReject(bytes memory request, bytes4 expected) internal {
        (bool ok, bytes memory reason) = address(portal).call(request);
        assert(!ok && keccak256(reason) == keccak256(abi.encodePacked(expected)));
    }
    function testWithdrawalWitness() public { checkWithdrawal(1 ether,10); assert(target.balance == 1 ether); }
}
