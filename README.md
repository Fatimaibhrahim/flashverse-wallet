````markdown
### **FlashPay System - Global Smart Contract Suite**

A comprehensive Ethereum smart contract ecosystem implementing **FlashIDRegistry**, **RelayerRegistry**, **TreasuryVault**, **Paymaster**, and **SmartAccount** with full integration tests. This system is designed for high security, extensibility, and ready-for-production deployment.

---

### **📦 Project Structure**

```text
.
├── src/
│   ├── FlashIDRegistry.sol
│   ├── RelayerRegistry.sol
│   ├── TreasuryVault.sol
│   ├── Paymaster.sol
│   └── SmartAccount.sol
├── test/
│   ├── FlashIDRegistry.t.sol
│   ├── RelayerRegistry.t.sol
│   ├── TreasuryVault.t.sol
│   ├── Paymaster.t.sol
│   ├── SmartAccount.t.sol
│   └── Integration.t.sol
├── lib/
│   ├── openzeppelin-contracts/
│   ├── forge-std/
│   └── account-abstraction/
├── foundry.toml
└── deploy/
    └── deploy.s.sol
````

-----

### **⚡ Features**

1.  **FlashIDRegistry**

      * Register, update, remove, and transfer unique usernames.
      * Strong validation for name length & allowed characters.
      * Event logging for all operations.

2.  **RelayerRegistry**

      * Register/deregister relayers with staking.
      * Slashing mechanism for misbehavior.
      * Active relayer management.

3.  **TreasuryVault**

      * Supports Ether & ERC20 deposits/withdrawals.
      * Daily caps and safe operations.
      * Multi-token support.
      * Events for all financial operations.

4.  **Paymaster**

      * ERC-4337 compliant account abstraction.
      * Tier-based gas payments for users.
      * Secure UserOperation validation & postOp handling.

5.  **SmartAccount**

      * Smart contract wallets for users.
      * Compatible with Paymaster and relayers.
      * Fully testable with integration scenarios.

-----

### **🧪 Testing**

Unit tests for each contract in `test/`.

Integration tests (`Integration.t.sol`) cover:

  * User registration and username edge cases.
  * Multi-relayer scenarios with staking/slashing.
  * Vault Ether & ERC20 deposits/withdrawals with daily caps.
  * SmartAccount operations via Paymaster.

Run tests with Foundry:

```bash
forge test --ffi
```

-----

### **🚀 Deployment**

Deploy all contracts with `deploy.s.sol` script.

Automatic setup:

  * Vault initialized with token support & daily caps.
  * Paymaster funded and user tiers set.
  * FlashIDRegistry populated with sample users.
  * RelayerRegistry initialized with active relayers.
  * SmartAccounts created for all users.

Supports local, testnet, and mainnet deployments.

```bash
forge script deploy/deploy.s.sol --broadcast --rpc-url <RPC_URL> --private-key <KEY>
```

-----

### **🔧 Foundry Configuration**

Compiler: Solidity 0.8.20, optimizer enabled, 200 runs.

Remappings:

```toml
[remappings]
@openzeppelin/=lib/openzeppelin-contracts/
@account-abstraction/=lib/account-abstraction/
forge-std/=lib/forge-std/src/
```

RPC endpoints (mainnet, Goerli, Sepolia) preconfigured in `foundry.toml`.

-----

### **🔐 Security Features**

  * `ReentrancyGuard` applied on all state-changing functions.
  * `Ownable`/`AccessControl` for administrative operations.
  * Safe ERC20 operations with OpenZeppelin's `SafeERC20`.
  * Validation & error handling for all user inputs.
  * Full event logging for transparency and monitoring.

-----

### **📈 Next Steps**

  * Optional: Integrate Multi-sig or DAO governance in place of `onlyOwner`.
  * Extend Paymaster tiers and daily limits dynamically.
  * Deploy on mainnet with real relayers and users.
  * Add off-chain monitoring & automation scripts.

<!-- end list -->

```
```
This project is now ready to be deployed.