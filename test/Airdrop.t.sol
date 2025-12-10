// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {Airdrop} from "../src/Airdrop.sol";
import {ACTXToken} from "../src/ACTXToken.sol";
import {
    ERC1967Proxy
} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Merkle} from "murky/Merkle.sol";

contract AirdropTest is Test {
    ACTXToken public token;
    Airdrop public airdrop;
    Merkle public m;

    address public admin = address(1);
    address public user1 = address(3);
    address public user2 = address(4);

    bytes32[] public data;
    bytes32 public root;

    function setUp() public {
        vm.startPrank(admin);

        // Deploy Token
        ACTXToken tokenImpl = new ACTXToken();
        ERC1967Proxy tokenProxy = new ERC1967Proxy(
            address(tokenImpl),
            abi.encodeCall(ACTXToken.initialize, (admin, admin))
        );
        token = ACTXToken(address(tokenProxy));

        // Setup Merkle Tree for Airdrop
        m = new Merkle();
        data = new bytes32[](2);
        data[0] = keccak256(
            bytes.concat(keccak256(abi.encode(user1, 100 * 10 ** 18)))
        );
        data[1] = keccak256(
            bytes.concat(keccak256(abi.encode(user2, 200 * 10 ** 18)))
        );
        root = m.getRoot(data);

        // Deploy Airdrop
        Airdrop airdropImpl = new Airdrop();
        ERC1967Proxy airdropProxy = new ERC1967Proxy(
            address(airdropImpl),
            abi.encodeCall(Airdrop.initialize, (address(token), root, admin))
        );
        airdrop = Airdrop(address(airdropProxy));

        // Fund Airdrop
        token.transfer(address(airdrop), 1000 * 10 ** 18);

        vm.stopPrank();
    }

    function test_Airdrop() public {
        bytes32[] memory proof = m.getProof(data, 0);

        vm.prank(user1);
        airdrop.claim(100 * 10 ** 18, proof);

        assertEq(token.balanceOf(user1), 100 * 10 ** 18);
        assertTrue(airdrop.hasClaimed(user1));
    }

    function test_Claim_AlreadyClaimed() public {
        bytes32[] memory proof = m.getProof(data, 0);

        vm.prank(user1);
        airdrop.claim(100 * 10 ** 18, proof);

        vm.prank(user1);
        vm.expectRevert("Airdrop: Already claimed");
        airdrop.claim(100 * 10 ** 18, proof);
    }

    function test_Claim_InvalidProof() public {
        bytes32[] memory proof = m.getProof(data, 1); // Wrong proof for user1

        vm.prank(user1);
        vm.expectRevert("Airdrop: Invalid proof");
        airdrop.claim(100 * 10 ** 18, proof);
    }

    function test_SetMerkleRoot() public {
        bytes32 newRoot = keccak256("newRoot");

        vm.prank(admin);
        airdrop.setMerkleRoot(newRoot);

        assertEq(airdrop.merkleRoot(), newRoot);
    }

    function test_SetMerkleRoot_Unauthorized() public {
        bytes32 newRoot = keccak256("newRoot");

        vm.prank(user1);
        vm.expectRevert(); // AccessControl
        airdrop.setMerkleRoot(newRoot);
    }

    function test_AirdropUpgrade() public {
        AirdropV2 newImpl = new AirdropV2();
        vm.prank(admin);
        airdrop.upgradeToAndCall(address(newImpl), "");

        AirdropV2 upgraded = AirdropV2(address(airdrop));
        assertEq(upgraded.version(), "v2");
    }
}

contract AirdropV2 is Airdrop {
    function version() public pure returns (string memory) {
        return "v2";
    }
}
