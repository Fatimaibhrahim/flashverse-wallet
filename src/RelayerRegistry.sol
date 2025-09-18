// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract RelayerRegistry is Ownable, ReentrancyGuard {
    struct Relayer {
        bool active;
        uint256 stake;
        uint256 index; // Position in activeRelayers array
    }

    mapping(address => Relayer) public relayers;
    address[] private activeRelayers;

    // Minimum stake to register
    uint256 public minStake = 1 ether;

    // Events
    event RelayerRegistered(address indexed relayer, uint256 stake);
    event RelayerDeregistered(address indexed relayer, uint256 returnedStake);
    event RelayerSlashed(address indexed relayer, uint256 amount);
    event MinStakeUpdated(uint256 newMinStake);

    // Set minimum stake (onlyOwner)
    function setMinStake(uint256 newMinStake) external onlyOwner {
        require(newMinStake > 0, "minStake > 0");
        minStake = newMinStake;
        emit MinStakeUpdated(newMinStake);
    }

    // Register relayer with stake
    function register() external payable nonReentrant {
        require(msg.value >= minStake, "Insufficient stake");
        Relayer storage r = relayers[msg.sender];
        require(!r.active, "Already registered");

        r.active = true;
        r.stake = msg.value;
        r.index = activeRelayers.length;
        activeRelayers.push(msg.sender);

        emit RelayerRegistered(msg.sender, msg.value);
    }

    // Deregister relayer and return stake
    function deregister() external nonReentrant {
        Relayer storage r = relayers[msg.sender];
        require(r.active, "Not registered");

        uint256 stakeToReturn = r.stake;

        // Effects before interaction
        _removeActiveRelayer(msg.sender);
        r.stake = 0;
        r.active = false;

        // Interaction
        (bool success, ) = payable(msg.sender).call{value: stakeToReturn}("");
        require(success, "Return failed");

        emit RelayerDeregistered(msg.sender, stakeToReturn);
    }

    // Owner can slash malicious relayer
    function slash(address relayerAddr, uint256 amount) external onlyOwner nonReentrant {
        Relayer storage r = relayers[relayerAddr];
        require(r.active, "Relayer inactive");
        require(amount > 0 && amount <= r.stake, "Invalid slash amount");

        r.stake -= amount;

        // If stake becomes zero, deregister relayer
        if (r.stake == 0) {
            _removeActiveRelayer(relayerAddr);
            r.active = false;
            emit RelayerDeregistered(relayerAddr, 0);
        }

        emit RelayerSlashed(relayerAddr, amount);
    }

    // Internal: remove relayer from activeRelayers array
    function _removeActiveRelayer(address relayerAddr) internal {
        uint256 index = relayers[relayerAddr].index;
        uint256 lastIndex = activeRelayers.length - 1;
        if (index != lastIndex) {
            address lastRelayer = activeRelayers[lastIndex];
            activeRelayers[index] = lastRelayer;
            relayers[lastRelayer].index = index;
        }
        activeRelayers.pop();
    }

    // View active relayers
    function getActiveRelayers() external view returns (address[] memory) {
        return activeRelayers;
    }

    // Check if a relayer is active
    function isActive(address relayerAddr) external view returns (bool) {
        return relayers[relayerAddr].active;
    }

    // Receive Ether fallback
    receive() external payable {
        revert("Direct deposits not allowed");
    }

    fallback() external payable {
        revert("Direct deposits not allowed");
    }
}