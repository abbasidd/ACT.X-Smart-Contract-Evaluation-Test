// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test, console} from "forge-std/Test.sol";
import {ACTXToken} from "../src/ACTXToken.sol";
import {
    ERC1967Proxy
} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {
    IAccessControl
} from "@openzeppelin/contracts/access/IAccessControl.sol";

contract ACTXTokenTest is Test {
    ACTXToken public token;
    ERC1967Proxy public proxy;

    address public admin = address(1);
    address public treasury = address(2);
    address public user1 = address(3);
    address public user2 = address(4);
    address public rewardManager = address(5);
    address public reservoir = address(6);

    bytes32 public constant REWARD_MANAGER_ROLE =
        keccak256("REWARD_MANAGER_ROLE");
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant DEFAULT_ADMIN_ROLE = 0x00;

    function setUp() public {
        vm.startPrank(admin);

        ACTXToken implementation = new ACTXToken();
        proxy = new ERC1967Proxy(
            address(implementation),
            abi.encodeCall(ACTXToken.initialize, (admin, treasury))
        );
        token = ACTXToken(address(proxy));

        token.grantRole(REWARD_MANAGER_ROLE, rewardManager);

        vm.stopPrank();
    }

    function test_Initialization() public {
        assertEq(token.name(), "ACT.X Token");
        assertEq(token.symbol(), "ACT.X");
        assertEq(token.totalSupply(), 100_000_000 * 10 ** 18);
        assertEq(token.balanceOf(treasury), 100_000_000 * 10 ** 18);

        assertTrue(token.hasRole(DEFAULT_ADMIN_ROLE, admin));
        assertTrue(token.hasRole(UPGRADER_ROLE, admin));
        assertTrue(token.hasRole(REWARD_MANAGER_ROLE, rewardManager));

        assertEq(token.getTaxRate(), 0);
        assertEq(token.getReservoirAddress(), treasury);
    }

    function test_SetTaxRate() public {
        vm.prank(admin);
        token.setTaxRate(200); // 2%
        assertEq(token.getTaxRate(), 200);

        vm.prank(user1);
        vm.expectRevert(); // AccessControl
        token.setTaxRate(300);
    }

    function test_SetReservoir() public {
        vm.prank(admin);
        token.setReservoirAddress(reservoir);
        assertEq(token.getReservoirAddress(), reservoir);
    }

    function test_TransferWithTax() public {
        // Setup tax and reservoir
        vm.startPrank(admin);
        token.setTaxRate(200); // 2%
        token.setReservoirAddress(reservoir);
        vm.stopPrank();

        // Treasury sends to user1 (should be taxed? No, treasury is not exempt in current logic unless it is reservoir)
        // Wait, logic says: if from == address(this) || from == _reservoirAddress || to == _reservoirAddress -> skip
        // Treasury is NOT address(this) and NOT reservoir (we set reservoir to address(6)).
        // So Treasury -> User1 SHOULD be taxed.

        uint256 amount = 1000 * 10 ** 18;

        vm.prank(treasury);
        token.transfer(user1, amount);

        uint256 tax = (amount * 200) / 10000; // 20
        uint256 received = amount - tax; // 980

        assertEq(token.balanceOf(user1), received);
        assertEq(token.balanceOf(reservoir), tax);
    }

    function test_TransferExemptions() public {
        vm.startPrank(admin);
        token.setTaxRate(200);
        token.setReservoirAddress(reservoir);
        vm.stopPrank();

        // 1. Reservoir -> User (Exempt)
        // First fund reservoir
        vm.prank(treasury);
        token.transfer(reservoir, 1000 * 10 ** 18); // Taxed

        uint256 reservoirStart = token.balanceOf(reservoir);

        vm.prank(reservoir);
        token.transfer(user1, 100 * 10 ** 18);

        // Should receive full amount
        assertEq(token.balanceOf(user1), 100 * 10 ** 18);
        assertEq(token.balanceOf(reservoir), reservoirStart - 100 * 10 ** 18);
    }

    function test_DistributeReward() public {
        // Fund the contract first (Reward Pool)
        uint256 poolAmount = 5000 * 10 ** 18;
        vm.prank(treasury);
        token.transfer(address(token), poolAmount);

        assertEq(token.balanceOf(address(token)), poolAmount);

        // Distribute
        uint256 rewardAmount = 100 * 10 ** 18;
        vm.prank(rewardManager);
        token.distributeReward(user1, rewardAmount);

        assertEq(token.balanceOf(user1), rewardAmount);
        assertEq(token.balanceOf(address(token)), poolAmount - rewardAmount);
    }

    function test_DistributeReward_Unauthorized() public {
        vm.prank(user1);
        vm.expectRevert();
        token.distributeReward(user1, 100);
    }

    function test_Upgrade() public {
        // 1. Setup initial state
        vm.startPrank(admin);
        token.setTaxRate(500); // 5%
        token.setReservoirAddress(reservoir);
        vm.stopPrank();

        vm.prank(treasury);
        token.transfer(user1, 1000 * 10 ** 18);

        // Verify initial state
        assertEq(token.getTaxRate(), 500);
        assertEq(token.balanceOf(user1), 950 * 10 ** 18); // 1000 - 5%
        assertEq(token.hasRole(UPGRADER_ROLE, admin), true);

        // 2. Perform Upgrade
        ACTXTokenV2 newImpl = new ACTXTokenV2();
        vm.prank(admin);
        token.upgradeToAndCall(address(newImpl), "");

        ACTXTokenV2 upgradedToken = ACTXTokenV2(address(token));

        // 3. Verify State Preservation
        assertEq(upgradedToken.version(), "v2");
        assertEq(
            upgradedToken.getTaxRate(),
            500,
            "Tax rate should be preserved"
        );
        assertEq(
            upgradedToken.getReservoirAddress(),
            reservoir,
            "Reservoir should be preserved"
        );
        assertEq(
            upgradedToken.balanceOf(user1),
            950 * 10 ** 18,
            "Balances should be preserved"
        );
        assertEq(
            upgradedToken.totalSupply(),
            100_000_000 * 10 ** 18,
            "Total supply should be preserved"
        );

        // 4. Verify Role Persistence
        assertTrue(
            upgradedToken.hasRole(DEFAULT_ADMIN_ROLE, admin),
            "Admin role should be preserved"
        );
        assertTrue(
            upgradedToken.hasRole(UPGRADER_ROLE, admin),
            "Upgrader role should be preserved"
        );
        assertTrue(
            upgradedToken.hasRole(REWARD_MANAGER_ROLE, rewardManager),
            "Reward Manager role should be preserved"
        );

        // 5. Verify New Functionality
        assertEq(
            upgradedToken.newFunction(),
            123,
            "New V2 function should work"
        );
    }

    function test_Upgrade_Unauthorized() public {
        ACTXTokenV2 newImpl = new ACTXTokenV2();

        vm.prank(user1); // Not admin/upgrader
        vm.expectRevert(); // Should revert with AccessControl error
        token.upgradeToAndCall(address(newImpl), "");
    }

    function testFuzz_Transfer(uint256 amount) public {
        // Cap amount to treasury balance
        amount = bound(amount, 1, token.balanceOf(treasury));

        vm.prank(treasury);
        token.transfer(user1, amount);

        // Default tax is 0, so full amount should be received
        assertEq(token.balanceOf(user1), amount);
    }

    function testFuzz_Tax(uint256 amount, uint256 taxRate) public {
        // Cap amount to treasury balance
        amount = bound(amount, 10000, token.balanceOf(treasury)); // Min 10000 to avoid rounding issues with small amounts
        // Cap tax rate to 10% (1000 bps)
        taxRate = bound(taxRate, 0, 1000);

        vm.startPrank(admin);
        token.setTaxRate(taxRate);
        token.setReservoirAddress(reservoir);
        vm.stopPrank();

        vm.prank(treasury);
        token.transfer(user1, amount);

        uint256 tax = (amount * taxRate) / 10000;
        uint256 received = amount - tax;

        assertEq(token.balanceOf(user1), received);
        assertEq(token.balanceOf(reservoir), tax);
    }
}

contract ACTXTokenV2 is ACTXToken {
    function version() public pure returns (string memory) {
        return "v2";
    }

    function newFunction() public pure returns (uint256) {
        return 123;
    }
}
