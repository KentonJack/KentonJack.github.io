// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ERC20} from "oz/token/ERC20/ERC20.sol";
import {ERC721} from "oz/token/ERC721/ERC721.sol";
import {ERC1155} from "oz/token/ERC1155/ERC1155.sol";

interface Caller { function prank(address) external; }

contract Coins is ERC20 {
    constructor() ERC20("Coins", "C") {}
    function fund(address to, uint256 n) external { _mint(to, n); }
}
contract Collectible is ERC721 {
    constructor() ERC721("Collectible", "C") {}
    function issue(address to, uint256 id) external { _mint(to, id); }
}
contract Items is ERC1155 {
    constructor() ERC1155("") {}
    function issue(address to, uint256 id, uint256 n) external { _mint(to, id, n, ""); }
}

contract TokenChecks {
    Caller constant vm = Caller(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant alice = address(0xA11CE);
    address constant bob = address(0xB0B);
    address constant delegate = address(0xD1);
    address constant stranger = address(0xD2);
    Coins coin;
    Collectible nft;
    Items items;

    function setUp() public {
        coin = new Coins();
        nft = new Collectible();
        items = new Items();
    }

    function checkERC20(uint256 opening, uint256 amount) public {
        require(amount <= opening);
        try this.runERC20(opening, amount) {} catch { assert(false); }
    }
    function runERC20(uint256 opening, uint256 amount) external {
        coin.fund(alice, opening);
        vm.prank(alice);
        assert(coin.transfer(alice, amount));
        assert(coin.balanceOf(alice) == opening && coin.balanceOf(bob) == 0);
        vm.prank(alice);
        assert(coin.transfer(bob, 0));
        assert(coin.balanceOf(alice) == opening && coin.balanceOf(bob) == 0);
        assert(coin.totalSupply() == opening);
    }

    function checkERC721(uint256 id, bool useDelegate) public {
        try this.runERC721(id, useDelegate) {} catch { assert(false); }
    }
    function runERC721(uint256 id, bool useDelegate) external {
        nft.issue(alice, id);
        vm.prank(alice);
        nft.approve(delegate, id);
        vm.prank(stranger);
        (bool allowed,) = address(nft).call(abi.encodeCall(nft.transferFrom, (alice, bob, id)));
        assert(!allowed && nft.ownerOf(id) == alice && nft.getApproved(id) == delegate);
        vm.prank(useDelegate ? delegate : alice);
        nft.transferFrom(alice, bob, id);
        assert(nft.ownerOf(id) == bob && nft.getApproved(id) == address(0));
        assert(nft.balanceOf(alice) == 0 && nft.balanceOf(bob) == 1);
    }

    function checkERC1155(uint128 gold, uint128 silver, uint128 sendGold, uint128 sendSilver) public {
        try this.runERC1155(gold, silver, sendGold, sendSilver) {} catch { assert(false); }
    }
    function runERC1155(uint128 gold, uint128 silver, uint128 sendGold, uint128 sendSilver) external {
        items.issue(alice, 1, gold);
        items.issue(alice, 2, silver);
        uint256[] memory ids = new uint256[](2);
        uint256[] memory values = new uint256[](2);
        ids[0] = 1; ids[1] = 2;
        values[0] = sendGold; values[1] = sendSilver;
        vm.prank(alice);
        (bool ok,) = address(items).call(abi.encodeCall(items.safeBatchTransferFrom, (alice,bob,ids,values,"")));
        assert(ok == (sendGold <= gold && sendSilver <= silver));
        uint256 g = ok ? sendGold : 0;
        uint256 s = ok ? sendSilver : 0;
        assert(items.balanceOf(alice,1) == gold-g && items.balanceOf(alice,2) == silver-s);
        assert(items.balanceOf(bob,1) == g && items.balanceOf(bob,2) == s);
    }

    function testTokenWitnesses() public {
        checkERC20(11, 11);
        checkERC721(7, true);
        checkERC1155(5, 2, 3, 3);
    }
    function testSuccessfulBatch() public {
        checkERC1155(5, 2, 3, 2);
    }
}
