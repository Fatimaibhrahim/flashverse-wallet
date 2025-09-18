// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract TreasuryVault is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // Supported ERC20 tokens
    mapping(address => bool) public supportedTokens;
    address[] public supportedTokensList;

    // Optional daily withdrawal cap for Ether
    uint256 public dailyEtherCap = type(uint256).max;
    uint256 public dailyEtherUsed;
    uint256 public lastEtherDay;

    // Events
    event EtherDeposited(address indexed sender, uint256 amount);
    event EtherWithdrawn(address indexed to, uint256 amount);
    event TokenDeposited(address indexed sender, address indexed token, uint256 amount);
    event TokenWithdrawn(address indexed to, address indexed token, uint256 amount);
    event TokenSupported(address token);
    event TokenUnsupported(address token);
    event DailyEtherCapUpdated(uint256 newCap);

    // -------------------------
    // Ether functions
    // -------------------------
    function depositEther() external payable {
        require(msg.value > 0, "Deposit > 0");
        emit EtherDeposited(msg.sender, msg.value);
    }

    function withdrawEther(address payable to, uint256 amount) external onlyOwner nonReentrant {
        _updateDailyEtherUsage(amount);
        require(amount <= address(this).balance, "Insufficient Ether");
        (bool success, ) = to.call{value: amount}("");
        require(success, "Transfer failed");
        emit EtherWithdrawn(to, amount);
    }

    function _updateDailyEtherUsage(uint256 amount) internal {
        uint256 today = block.timestamp / 1 days;
        if (today > lastEtherDay) {
            dailyEtherUsed = 0;
            lastEtherDay = today;
        }
        require(dailyEtherUsed + amount <= dailyEtherCap, "Daily cap exceeded");
        dailyEtherUsed += amount;
    }

    function setDailyEtherCap(uint256 newCap) external onlyOwner {
        dailyEtherCap = newCap;
        emit DailyEtherCapUpdated(newCap);
    }

    // -------------------------
    // ERC20 functions
    // -------------------------
    function supportToken(address token) external onlyOwner {
        require(!supportedTokens[token], "Already supported");
        supportedTokens[token] = true;
        supportedTokensList.push(token);
        emit TokenSupported(token);
    }

    function unsupportToken(address token) external onlyOwner {
        require(supportedTokens[token], "Not supported");
        supportedTokens[token] = false;
        emit TokenUnsupported(token);
    }

    function depositToken(address token, uint256 amount) external {
        require(supportedTokens[token], "Token not supported");
        require(amount > 0, "Amount > 0");
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        emit TokenDeposited(msg.sender, token, amount);
    }

    function withdrawToken(address token, address to, uint256 amount) external onlyOwner nonReentrant {
        require(supportedTokens[token], "Token not supported");
        require(IERC20(token).balanceOf(address(this)) >= amount, "Insufficient token balance");
        IERC20(token).safeTransfer(to, amount);
        emit TokenWithdrawn(to, token, amount);
    }

    // -------------------------
    // View helpers
    // -------------------------
    function isTokenSupported(address token) external view returns (bool) {
        return supportedTokens[token];
    }

    function getSupportedTokens() external view returns (address[] memory) {
        return supportedTokensList;
    }

    receive() external payable {
        emit EtherDeposited(msg.sender, msg.value);
    }

    fallback() external payable {
        revert("Direct call not allowed");
    }
}