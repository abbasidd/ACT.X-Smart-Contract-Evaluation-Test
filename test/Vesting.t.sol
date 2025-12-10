// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {Vesting} from "../src/Vesting.sol";
import {ACTXToken} from "../src/ACTXToken.sol";
import {
    ERC1967Proxy
} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract VestingTest is Test {
    ACTXToken public token;
    Vesting public vesting;

    address public admin = address(1);
    address public beneficiary = address(2);

    function setUp() public {
        vm.startPrank(admin);

        // Deploy Token
        ACTXToken tokenImpl = new ACTXToken();
        ERC1967Proxy tokenProxy = new ERC1967Proxy(
            address(tokenImpl),
            abi.encodeCall(ACTXToken.initialize, (admin, admin))
        );
        token = ACTXToken(address(tokenProxy));

        // Deploy Vesting (4 years, 1 year cliff)
        Vesting vestingImpl = new Vesting();
        uint64 start = uint64(block.timestamp);
        uint64 duration = 4 * 365 days;
        ERC1967Proxy vestingProxy = new ERC1967Proxy(
            address(vestingImpl),
            abi.encodeCall(
                Vesting.initialize,
                (beneficiary, start, duration, admin)
            )
        );
        vesting = Vesting(payable(address(vestingProxy)));

        // Fund Vesting
        token.transfer(address(vesting), 1000 * 10 ** 18);

        vm.stopPrank();
    }

    function test_Vesting() public {
        // Before cliff (0 to 1 year - 1 second)
        assertEq(vesting.releasable(address(token)), 0);

        // At cliff (1 year)
        vm.warp(block.timestamp + 365 days);
        // VestingWallet linear vesting: total * (timestamp - start) / duration
        // At 1 year (25% of 4 years): 1000 * 0.25 = 250
        assertEq(vesting.releasable(address(token)), 250 * 10 ** 18);

        // Release
        vm.prank(beneficiary);
        vesting.release(address(token));
        assertEq(token.balanceOf(beneficiary), 250 * 10 ** 18);
        assertEq(vesting.releasable(address(token)), 0);

        // At 2 years (50%)
        vm.warp(block.timestamp + 365 days);
        assertEq(vesting.releasable(address(token)), 250 * 10 ** 18); // Another 25%

        // At end (4 years)
        vm.warp(block.timestamp + 2 * 365 days); // +2 more years
        // Total vested: 1000. Released: 250. Releasable: 750.
        assertEq(vesting.releasable(address(token)), 750 * 10 ** 18);

        vm.prank(beneficiary);
        vesting.release(address(token));
        assertEq(token.balanceOf(beneficiary), 1000 * 10 ** 18); // Total
    }

    function test_VestingUpgrade() public {
        VestingV2 newImpl = new VestingV2();
        vm.prank(admin);
        vesting.upgradeToAndCall(address(newImpl), "");

        VestingV2 upgraded = VestingV2(payable(address(vesting)));
        assertEq(upgraded.version(), "v2");
    }
}

contract VestingV2 is Vesting {
    function version() public pure returns (string memory) {
        return "v2";
    }
}
