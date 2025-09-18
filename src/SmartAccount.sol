// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "account-abstraction/contracts/smart-account/SmartAccount.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

contract SmartAccount is SmartAccount, Ownable, ReentrancyGuard {
    using ECDSA for bytes32;

    uint256 private _nonce;
    // Optional: daily transaction cap to prevent abuse
    uint256 public dailyTxLimit = 10 ether;
    uint256 public dailyTxTotal;
    uint256 public lastTxDay;

    // Events
    event Deposit(address indexed sender, uint256 amount);
    event Executed(address indexed to, uint256 value, bytes data);
    event OwnerUpdated(address indexed oldOwner, address indexed newOwner);
    event DailyLimitUpdated(uint256 newLimit);

    receive() external payable {
        emit Deposit(msg.sender, msg.value);
    }

    // Execute transaction with Reentrancy and rate-limit
    function executeTransaction(
        address to,
        uint256 value,
        bytes calldata data
    ) external onlyOwner nonReentrant {
        _updateDailyLimit(value);
        (bool success, ) = to.call{value: value}(data);
        require(success, "Transaction failed");
        emit Executed(to, value, data);
        _nonce++;
    }

    // Update daily transaction usage
    function _updateDailyLimit(uint256 amount) internal {
        uint256 today = block.timestamp / 1 days;
        if (today > lastTxDay) {
            dailyTxTotal = 0;
            lastTxDay = today;
        }
        require(dailyTxTotal + amount <= dailyTxLimit, "Daily limit exceeded");
        dailyTxTotal += amount;
    }

    // ERC-4337 skeleton functions
    function getNonce() external view returns (uint256) {
        return _nonce;
    }

    function validateUserOp(
        UserOperation calldata userOp,
        bytes32 userOpHash,
        uint256 missingWalletFunds
    ) external override returns (uint256 validationData) {
        require(msg.sender == entryPoint(), "Caller must be EntryPoint");
        require(owner() == userOp.sender, "Invalid sender");
        // Optional: signature verification
        bytes32 hash = userOpHash.toEthSignedMessageHash();
        address signer = hash.recover(userOp.signature);
        require(signer == owner(), "Invalid signature");
        return 0;
    }

    // Admin: update daily transaction limit
    function updateDailyLimit(uint256 newLimit) external onlyOwner {
        dailyTxLimit = newLimit;
        emit DailyLimitUpdated(newLimit);
    }
}