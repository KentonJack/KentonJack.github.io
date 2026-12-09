// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {OFT} from "oft/OFT.sol";

contract EndpointFixture { function setDelegate(address) external {} }
contract NativeToken is OFT {
    constructor(address endpoint) OFT("OFT", "OFT", endpoint, msg.sender) {}
    function decimals() public pure override returns (uint8) { return 6; }
    function seed(address holder, uint256 n) external { _mint(holder,n); }
    function debit(address holder, uint256 amount) external returns (uint64) {
        (,uint256 received) = _debit(holder, amount, 0, 2);
        return _toSD(received);
    }
    function deliver(address recipient, uint64 sharedAmount) external {
        _credit(recipient, _toLD(sharedAmount), 1);
    }
}
contract OFTCheck {
    NativeToken source;
    NativeToken destination;
    function setUp() public {
        address endpoint = address(new EndpointFixture());
        source = new NativeToken(endpoint);
        destination = new NativeToken(endpoint);
    }
    function checkOFT(uint64 units) public {
        try this.runOFT(units) {} catch { assert(false); }
    }
    function runOFT(uint64 units) external {
        uint256 transferable = units;
        uint256 opening = transferable + 3;
        source.seed(address(this), opening);
        uint64 message = source.debit(address(this), transferable);
        assert(message == units && source.balanceOf(address(this)) == 3);
        assert(source.totalSupply() + transferable + destination.totalSupply() == opening);
        destination.deliver(address(this), message);
        assert(destination.balanceOf(address(this)) == transferable);
        assert(source.totalSupply() + destination.totalSupply() == opening);
    }
    function testOFTWitness() public { checkOFT(10); }
}
