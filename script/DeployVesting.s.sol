// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {Vesting} from "../src/Vesting.sol";
import {
    ERC1967Proxy
} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployVesting is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        address admin = deployer; // Replace with Multi-sig
        address beneficiary = address(0x123); // Replace with actual beneficiary
        uint64 start = uint64(block.timestamp);
        uint64 duration = 4 * 365 days;

        vm.startBroadcast(deployerPrivateKey);

        Vesting implementation = new Vesting();
        bytes memory initData = abi.encodeCall(
            Vesting.initialize,
            (beneficiary, start, duration, admin)
        );
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(implementation),
            initData
        );

        console.log("Vesting Proxy deployed at:", address(proxy));

        vm.stopBroadcast();
    }
}
