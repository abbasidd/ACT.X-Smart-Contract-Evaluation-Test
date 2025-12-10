// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {ACTXToken} from "../src/ACTXToken.sol";
import {
    ERC1967Proxy
} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployACTXToken is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        address admin = deployer; // Replace with Multi-sig
        address treasury = deployer; // Replace with Treasury Multi-sig

        vm.startBroadcast(deployerPrivateKey);

        ACTXToken implementation = new ACTXToken();
        bytes memory initData = abi.encodeCall(
            ACTXToken.initialize,
            (admin, treasury)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(implementation),
            initData
        );

        console.log("ACT.X Token Proxy deployed at:", address(proxy));

        vm.stopBroadcast();
    }
}
