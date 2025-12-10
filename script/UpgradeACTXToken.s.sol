// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {ACTXToken} from "../src/ACTXToken.sol";
import {
    UUPSUpgradeable
} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

contract UpgradeACTXToken is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address proxyAddress = vm.envAddress("PROXY_ADDRESS");

        vm.startBroadcast(deployerPrivateKey);

        ACTXToken newImplementation = new ACTXToken();
        console.log(
            "New ACT.X Token Implementation deployed at:",
            address(newImplementation)
        );

        UUPSUpgradeable(proxyAddress).upgradeToAndCall(
            address(newImplementation),
            ""
        );
        console.log("ACT.X Token Proxy upgraded");

        vm.stopBroadcast();
    }
}
