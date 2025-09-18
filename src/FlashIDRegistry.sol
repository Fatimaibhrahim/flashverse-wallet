// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract FlashIDRegistry is Ownable, ReentrancyGuard {
    struct Record {
        address owner;
        string name;
        uint256 registeredAt;
    }

    mapping(string => Record) private nameToRecord;
    mapping(address => string) private ownerToName;

    uint256 public constant MAX_NAME_LENGTH = 32;

    event NameRegistered(address indexed user, string name);
    event NameUpdated(address indexed user, string oldName, string newName);
    event NameRemoved(address indexed user, string name);
    event NameTransferred(address indexed from, address indexed to, string name);

    // -------------------------
    // Utility
    // -------------------------
    function _validateName(string calldata name) internal pure {
        bytes memory b = bytes(name);
        require(b.length > 0, "Name required");
        require(b.length <= MAX_NAME_LENGTH, "Name too long");
        // Optional: check for allowed chars (a-zA-Z0-9)
        for (uint i; i < b.length; i++) {
            bytes1 char = b[i];
            require(
                (char >= 0x30 && char <= 0x39) || // 0-9
                (char >= 0x41 && char <= 0x5A) || // A-Z
                (char >= 0x61 && char <= 0x7A),   // a-z
                "Invalid character"
            );
        }
    }

    // -------------------------
    // Register / Update / Remove
    // -------------------------
    function registerName(string calldata name) external nonReentrant {
        _validateName(name);
        require(nameToRecord[name].owner == address(0), "Name taken");
        require(bytes(ownerToName[msg.sender]).length == 0, "Already registered");

        nameToRecord[name] = Record(msg.sender, name, block.timestamp);
        ownerToName[msg.sender] = name;

        emit NameRegistered(msg.sender, name);
    }

    function updateName(string calldata newName) external nonReentrant {
        _validateName(newName);
        string memory currentName = ownerToName[msg.sender];
        require(bytes(currentName).length > 0, "No existing name");
        require(nameToRecord[newName].owner == address(0), "New name taken");

        nameToRecord[newName] = Record(msg.sender, newName, block.timestamp);
        delete nameToRecord[currentName];
        ownerToName[msg.sender] = newName;

        emit NameUpdated(msg.sender, currentName, newName);
    }

    function removeName() external nonReentrant {
        string memory currentName = ownerToName[msg.sender];
        require(bytes(currentName).length > 0, "No existing name");

        delete nameToRecord[currentName];
        delete ownerToName[msg.sender];

        emit NameRemoved(msg.sender, currentName);
    }

    // Transfer name to another user
    function transferName(address to) external nonReentrant {
        require(to != address(0), "Invalid recipient");
        string memory currentName = ownerToName[msg.sender];
        require(bytes(currentName).length > 0, "No existing name");
        require(bytes(ownerToName[to]).length == 0, "Recipient already has a name");

        ownerToName[to] = currentName;
        ownerToName[msg.sender] = "";
        nameToRecord[currentName].owner = to;

        emit NameTransferred(msg.sender, to, currentName);
    }

    // -------------------------
    // View functions
    // -------------------------
    function getOwnerByName(string calldata name) external view returns (address) {
        return nameToRecord[name].owner;
    }

    function getNameByOwner(address user) external view returns (string memory) {
        return ownerToName[user];
    }
}