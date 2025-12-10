// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {
    VestingWalletUpgradeable
} from "@openzeppelin/contracts-upgradeable/finance/VestingWalletUpgradeable.sol";
import {
    AccessControlUpgradeable
} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {
    UUPSUpgradeable
} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

/// @title ACT.X Vesting (Upgradeable)
/// @notice Handles vesting of ACT.X tokens for team and advisors.
/// @dev Inherits from OpenZeppelin's VestingWalletUpgradeable and UUPSUpgradeable.
contract Vesting is
    VestingWalletUpgradeable,
    AccessControlUpgradeable,
    UUPSUpgradeable
{
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address beneficiary,
        uint64 startTimestamp,
        uint64 durationSeconds,
        address admin
    ) public initializer {
        __VestingWallet_init(beneficiary, startTimestamp, durationSeconds);
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(UPGRADER_ROLE, admin);
    }

    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyRole(UPGRADER_ROLE) {}

    /// @dev Override vesting schedule to implement a 1-year cliff.
    ///      The cliff is 25% of the duration (1 year out of 4).
    function _vestingSchedule(
        uint256 totalAllocation,
        uint64 timestamp
    ) internal view override returns (uint256) {
        if (timestamp < start() + 365 days) {
            return 0;
        } else {
            return super._vestingSchedule(totalAllocation, timestamp);
        }
    }
}
