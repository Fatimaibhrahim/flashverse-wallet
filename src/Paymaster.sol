// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "account-abstraction/contracts/interfaces/IPaymaster.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

contract Paymaster is IPaymaster, Ownable, ReentrancyGuard {
    using ECDSA for bytes32;

    struct UserTier {
        uint256 maxGasPerDay;
        uint256 usedGasToday;
        uint256 lastDay;
    }

    mapping(address => UserTier) public userTiers;

    uint256 public totalFunds;

    address public entryPointAddress; // EntryPoint for ERC-4337 calls

    // Events
    event GasSponsored(address indexed user, uint256 gasAmount);
    event FundsDeposited(address indexed sender, uint256 amount);
    event FundsWithdrawn(address indexed receiver, uint256 amount);
    event UserTierUpdated(address indexed user, uint256 maxGasPerDay);
    event EntryPointUpdated(address indexed newEntryPoint);

    modifier onlyEntryPoint() {
        require(msg.sender == entryPointAddress, "Caller is not EntryPoint");
        _;
    }

    constructor(address _entryPoint) {
        require(_entryPoint != address(0), "Invalid EntryPoint");
        entryPointAddress = _entryPoint;
    }

    function setEntryPoint(address _entryPoint) external onlyOwner {
        require(_entryPoint != address(0), "Invalid EntryPoint");
        entryPointAddress = _entryPoint;
        emit EntryPointUpdated(_entryPoint);
    }

    // Deposit funds
    function deposit() public payable {
        require(msg.value > 0, "Must deposit > 0");
        totalFunds += msg.value;
        emit FundsDeposited(msg.sender, msg.value);
    }

    // Withdraw funds
    function withdraw(address payable to, uint256 amount) external onlyOwner nonReentrant {
        require(amount > 0 && amount <= totalFunds, "Invalid amount");
        totalFunds -= amount;
        (bool success, ) = to.call{value: amount}("");
        require(success, "Transfer failed");
        emit FundsWithdrawn(to, amount);
    }

    // Set user tier
    function setUserTier(address user, uint256 maxGasPerDay) external onlyOwner {
        require(user != address(0), "Invalid user");
        require(maxGasPerDay > 0, "maxGasPerDay > 0");
        UserTier storage tier = userTiers[user];
        tier.maxGasPerDay = maxGasPerDay;
        tier.usedGasToday = 0;
        tier.lastDay = block.timestamp / 1 days;
        emit UserTierUpdated(user, maxGasPerDay);
    }

    // Validate UserOperation
    function validatePaymasterUserOp(
        UserOperation calldata userOp,
        bytes32 userOpHash,
        uint256 maxCost
    ) external view override onlyEntryPoint returns (bytes memory context, uint256 validationData) {
        UserTier memory tier = userTiers[userOp.sender];
        uint256 today = block.timestamp / 1 days;
        uint256 usedGas = tier.usedGasToday;

        if (tier.lastDay < today) {
            usedGas = 0;
        }

        require(usedGas + maxCost <= tier.maxGasPerDay, "Exceeds daily gas limit");

        // Optional: signature verification for security
        bytes32 hash = userOpHash.toEthSignedMessageHash();
        address signer = hash.recover(userOp.signature);
        require(signer == userOp.sender, "Invalid signature");

        context = abi.encode(userOp.sender, maxCost);
        validationData = 0;
    }

    // Post-operation processing
    function postOp(
        PostOpMode mode,
        bytes calldata context,
        uint256 actualGasCost
    ) external override onlyEntryPoint nonReentrant {
        (address user, uint256 maxCost) = abi.decode(context, (address, uint256));
        UserTier storage tier = userTiers[user];
        uint256 today = block.timestamp / 1 days;

        if (tier.lastDay < today) {
            tier.usedGasToday = 0;
            tier.lastDay = today;
        }

        require(actualGasCost <= totalFunds, "Insufficient contract funds");
        totalFunds -= actualGasCost;
        tier.usedGasToday += actualGasCost;

        emit GasSponsored(user, actualGasCost);
    }

    receive() external payable {
        deposit();
    }

    fallback() external payable {
        deposit();
    }
}