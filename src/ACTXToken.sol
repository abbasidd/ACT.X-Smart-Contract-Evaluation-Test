// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import {ERC20BurnableUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20BurnableUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

/// @title ACT.X Token
/// @notice The native rewards token for the BlessUP ecosystem.
/// @dev ERC-20 UUPS Upgradeable token with tax recycling and role-based reward distribution.
contract ACTXToken is 
    ERC20Upgradeable, 
    ERC20BurnableUpgradeable, 
    AccessControlUpgradeable, 
    UUPSUpgradeable 
{
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant REWARD_MANAGER_ROLE = keccak256("REWARD_MANAGER_ROLE");

    uint256 public constant MAX_SUPPLY = 100_000_000 * 10**18;
    
    // Tax rate in basis points (e.g., 200 = 2%)
    uint256 private _taxRateBasisPoints;
    // Address to receive the tax (Reservoir)
    address private _reservoirAddress;

    event TaxRateUpdated(uint256 newTaxRate);
    event ReservoirAddressUpdated(address newReservoir);
    event RewardDistributed(address indexed to, uint256 amount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address defaultAdmin, address treasury) public initializer {
        __ERC20_init("ACT.X Token", "ACT.X");
        __ERC20Burnable_init();
        __AccessControl_init();


        _grantRole(DEFAULT_ADMIN_ROLE, defaultAdmin);
        _grantRole(UPGRADER_ROLE, defaultAdmin);
        
        // Mint fixed total supply to treasury
        _mint(treasury, MAX_SUPPLY);
        
        // Default tax rate 0 initially, can be set by admin
        _taxRateBasisPoints = 0;
        _reservoirAddress = treasury;
    }

    function _authorizeUpgrade(address newImplementation)
        internal
        onlyRole(UPGRADER_ROLE)
        override
    {}

    // --- Governance Functions ---

    function setTaxRate(uint256 newTaxRate) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newTaxRate <= 1000, "Tax rate cannot exceed 10%");
        _taxRateBasisPoints = newTaxRate;
        emit TaxRateUpdated(newTaxRate);
    }

    function setReservoirAddress(address newReservoir) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newReservoir != address(0), "Invalid reservoir address");
        _reservoirAddress = newReservoir;
        emit ReservoirAddressUpdated(newReservoir);
    }

    function getTaxRate() external view returns (uint256) {
        return _taxRateBasisPoints;
    }

    function getReservoirAddress() external view returns (address) {
        return _reservoirAddress;
    }

    // --- Reward Distribution ---

    /// @notice Distributes rewards from the contract's balance to a recipient.
    /// @dev Requires the contract to hold tokens (e.g. sent from Treasury).
    ///      Alternatively, if the design requires minting, we would use _mint, 
    ///      but the supply is fixed. So this function assumes the contract 
    ///      is funded or has allowance. 
    ///      Given the prompt "issuance from pre-allocated pool", and "Treasury may allocate",
    ///      we'll assume the contract *is* the pool or has access to it.
    ///      For simplicity and security, we'll assume the contract holds the reward pool balance.
    function distributeReward(address to, uint256 amount) external onlyRole(REWARD_MANAGER_ROLE) {
        require(balanceOf(address(this)) >= amount, "Insufficient reward pool balance");
        _transfer(address(this), to, amount);
        emit RewardDistributed(to, amount);
    }

    // --- Tax Logic ---

    function _update(address from, address to, uint256 value) internal override {
        // Skip tax for minting and burning
        if (from == address(0) || to == address(0)) {
            super._update(from, to, value);
            return;
        }

        // Skip tax if tax rate is 0 or reservoir is not set
        if (_taxRateBasisPoints == 0 || _reservoirAddress == address(0)) {
            super._update(from, to, value);
            return;
        }

        // Check for exemptions? 
        // Usually, the contract itself, the treasury, or the reservoir might be exempt 
        // to prevent taxing the tax or rewards.
        // For now, let's exempt the contract itself (reward pool) and the reservoir.
        if (from == address(this) || from == _reservoirAddress || to == _reservoirAddress) {
            super._update(from, to, value);
            return;
        }

        uint256 taxAmount = (value * _taxRateBasisPoints) / 10000;
        uint256 amountAfterTax = value - taxAmount;

        if (taxAmount > 0) {
            super._update(from, _reservoirAddress, taxAmount);
        }
        super._update(from, to, amountAfterTax);
    }
}
