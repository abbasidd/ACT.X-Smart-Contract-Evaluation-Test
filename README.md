# ACT.X Token Project

## Overview
ACT.X is the native rewards token for the BlessUP ecosystem, designed to incentivize positive actions. It is an ERC-20 UUPS-upgradeable token built on Base L2, featuring role-based reward distribution and a transaction tax for sustainability.

## Architecture

### Smart Contracts
- **ACTXToken.sol**: The core token contract.
    - **Inheritance**: `ERC20Upgradeable`, `ERC20BurnableUpgradeable`, `AccessControlUpgradeable`, `UUPSUpgradeable`.
    - **Roles**:
        - `DEFAULT_ADMIN_ROLE`: Managed by a Multi-sig wallet. Controls tax rates, reservoir address, and upgrades.
        - `REWARD_MANAGER_ROLE`: Authorized to distribute rewards via `distributeReward`.
        - `UPGRADER_ROLE`: Authorized to upgrade the contract implementation.
    - **Tax Mechanism**: A configurable tax (basis points) is deducted from transfers (excluding exemptions) and sent to a `reservoirAddress`.
    - **Rewards**: `distributeReward` allows the `REWARD_MANAGER` to transfer tokens from the contract's pool to users.

### RPC Node Integration
The RPC node acts as the bridge between the off-chain BlessUP app and the on-chain ACT.X economy.
- **Read**: Checks balances, validates eligibility.
- **Write**: Executes `distributeReward` transactions when users complete tasks.
- **Tax**: The tax logic is enforced on-chain during every `transfer`.

## Setup

### Prerequisites
- [Foundry](https://book.getfoundry.sh/getting-started/installation)

### Installation
```bash
forge install
```

## Testing
Run the comprehensive test suite:
```bash
forge test
```

Key tests include:
- `test_Initialization`: Verifies supply and initial roles.
- `test_TransferWithTax`: Verifies tax deduction and reservoir receipt.
- `test_DistributeReward`: Verifies role-protected reward issuance.
- `test_Upgrade`: Verifies UUPS upgradeability.

## Deployment
1. Set your `PRIVATE_KEY` in the environment.
2. Run the deployment script:
```bash
forge script script/DeployACTX.s.sol --rpc-url <YOUR_RPC_URL> --broadcast
```

## Upgrade
To upgrade the contract implementation:
1. Set `PRIVATE_KEY` and `PROXY_ADDRESS` in the environment.
2. Run the upgrade script:
```bash
forge script script/UpgradeACTX.s.sol --rpc-url <YOUR_RPC_URL> --broadcast
```
Note: The signer must have the `UPGRADER_ROLE`.

## Security
- **Access Control**: Critical functions are protected by `AccessControl`.
- **Upgradeability**: Restricted to `UPGRADER_ROLE` (Multi-sig).
- **Tax Limits**: Tax rate is capped at 10% to prevent abuse.

## RPC Node Integration Plan
The RPC Node is the critical bridge between the BlessUP App (off-chain) and the ACT.X Token (on-chain).

### Architecture
1.  **Hot Wallet**: A secure backend service holding the private key of the `REWARD_MANAGER_ROLE`.
2.  **Queue System**: A message queue (e.g., Redis/RabbitMQ) to handle reward requests from the app.
3.  **Nonce Manager**: A local database to track the next nonce for the Hot Wallet to prevent "Replacement underpriced" errors during high load.

### Workflow
1.  **User Action**: User completes 15 mins of media. App verifies and sends event to Queue.
2.  **Processing**: RPC Node worker picks up event.
3.  **Transaction**: Worker signs `distributeReward(user, amount)` transaction.
4.  **Broadcast**: Transaction sent to Base L2 RPC.
5.  **Confirmation**: Worker listens for `RewardDistributed` event to confirm success.

### RPC Node Roles & Rationale
The RPC node ensures the "micro" in micro-rewards is instant and reliable.

1.  **Read Operations**:
    *   **Eligibility Check**: Verify if a user has met the 15-minute media requirement.
    *   **Balance/Reward Check**: Display real-time user balances.
    *   **Supply Check**: Monitor total supply and treasury status.

2.  **Write Operations**:
    *   **Reward Issuance**: Broadcast `distributeReward()` transactions immediately upon verification.
    *   **High-Frequency**: Handle high TPS for micro-payments without lag.

3.  **Tax Execution**:
    *   Ensure the **2% Transaction Tax** logic is consistently executed on-chain during transfers to refill the reservoir.

### Gas Abstraction
The Hot Wallet pays all gas fees. Users receive ACT.X without needing ETH for gas.
