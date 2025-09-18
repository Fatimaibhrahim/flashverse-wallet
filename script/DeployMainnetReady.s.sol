// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/SmartAccount.sol";
import "../src/Paymaster.sol";
import "../src/FlashIDRegistry.sol";
import "../src/RelayerRegistry.sol";
import "../src/TreasuryVault.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

// Test ERC20 token for Vault
contract TestToken is ERC20 {
    constructor() ERC20("Test Token", "TTK") {
        _mint(msg.sender, 1000 ether);
    }
}

contract DeployMainnetReady is Script {
    address[] users;
    address[] relayers;

    constructor(address[] memory _users, address[] memory _relayers) {
        users = _users;
        relayers = _relayers;
    }

    function run() external {
        vm.startBroadcast();

        console.log("=== Deploying Contracts ===");

        // -------------------------
        // Deploy Vault
        // -------------------------
        TreasuryVault vault = new TreasuryVault();
        console.log("TreasuryVault deployed at:", address(vault));

        // Deploy TestToken and initialize Vault
        TestToken token = new TestToken();
        vault.supportToken(address(token));
        vault.setDailyEtherCap(2 ether);
        console.log("Vault initialized: token supported & daily cap set");

        // -------------------------
        // Deploy Paymaster
        // -------------------------
        Paymaster paymaster = new Paymaster();
        console.log("Paymaster deployed at:", address(paymaster));

        // Owner should fund Paymaster manually from wallet
        console.log("Please fund Paymaster manually with Ether before using.");
        
        // Assign user tiers
        for (uint i = 0; i < users.length; i++) {
            paymaster.setUserTier(users[i], 0.5 ether);
        }
        console.log("Paymaster initialized: user tiers set");

        // -------------------------
        // Deploy FlashIDRegistry
        // -------------------------
        FlashIDRegistry flashID = new FlashIDRegistry();
        console.log("FlashIDRegistry deployed at:", address(flashID));
        
        // Register user names manually or via transaction from users
        console.log("Users must register their names manually via FlashIDRegistry.");

        // -------------------------
        // Deploy RelayerRegistry
        // -------------------------
        RelayerRegistry relayerRegistry = new RelayerRegistry();
        console.log("RelayerRegistry deployed at:", address(relayerRegistry));
        console.log("Relayers must register themselves with stake manually.");

        // -------------------------
        // Deploy SmartAccounts
        // -------------------------
        SmartAccount[] memory accounts = new SmartAccount[](users.length);
        for (uint i = 0; i < users.length; i++) {
            accounts[i] = new SmartAccount(users[i]);
            console.log("SmartAccount deployed for user:", users[i], "at", address(accounts[i]));
        }

        console.log("=== Deployment Complete ===");

        vm.stopBroadcast();
    }
}