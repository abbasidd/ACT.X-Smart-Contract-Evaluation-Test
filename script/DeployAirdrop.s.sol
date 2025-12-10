// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {Airdrop} from "../src/Airdrop.sol";
import {
    ERC1967Proxy
} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployAirdrop is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        address admin = deployer; // Replace with Multi-sig
        address tokenAddress = vm.envAddress("TOKEN_ADDRESS"); // Token must be deployed first
        bytes32 merkleRoot = bytes32(0); // Replace with actual root

        vm.startBroadcast(deployerPrivateKey);

        Airdrop implementation = new Airdrop();
        bytes memory initData = abi.encodeCall(
            Airdrop.initialize,
            (tokenAddress, merkleRoot, admin)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(implementation),
            initData
        );

        console.log("Airdrop Proxy deployed at:", address(proxy));

        vm.stopBroadcast();
    }
}
