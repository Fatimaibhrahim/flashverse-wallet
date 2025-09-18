// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/FlashIDRegistry.sol";

contract FlashIDRegistryTest is Test {
    FlashIDRegistry registry;
    address user1;
    address user2;
    address user3;

    event NameRegistered(address indexed user, string name);
    event NameUpdated(address indexed user, string oldName, string newName);
    event NameRemoved(address indexed user, string name);
    event NameTransferred(address indexed from, address indexed to, string name);

    function setUp() public {
        registry = new FlashIDRegistry();
        user1 = address(0x111);
        user2 = address(0x222);
        user3 = address(0x333);
    }

    function testRegisterName() public {
        vm.prank(user1);
        vm.expectEmit(true, false, false, true);
        emit NameRegistered(user1, "Alice");
        registry.registerName("Alice");

        assertEq(registry.getOwnerByName("Alice"), user1);
        assertEq(registry.getNameByOwner(user1), "Alice");
    }

    function testRegisterFailsIfNameTaken() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user2);
        vm.expectRevert("Name taken");
        registry.registerName("Alice");
    }

    function testRegisterFailsIfUserAlreadyHasName() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user1);
        vm.expectRevert("Already registered");
        registry.registerName("Bob");
    }

    function testUpdateName() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user1);
        vm.expectEmit(true, false, false, true);
        emit NameUpdated(user1, "Alice", "Alice2");
        registry.updateName("Alice2");

        assertEq(registry.getOwnerByName("Alice2"), user1);
        assertEq(registry.getNameByOwner(user1), "Alice2");
    }

    function testUpdateFailsIfNewNameTaken() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user2);
        registry.registerName("Bob");

        vm.prank(user1);
        vm.expectRevert("New name taken");
        registry.updateName("Bob");
    }

    function testRemoveName() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user1);
        vm.expectEmit(true, false, false, true);
        emit NameRemoved(user1, "Alice");
        registry.removeName();

        assertEq(registry.getOwnerByName("Alice"), address(0));
        assertEq(registry.getNameByOwner(user1), "");
    }

    function testRemoveFailsIfNoName() public {
        vm.prank(user2);
        vm.expectRevert("No existing name");
        registry.removeName();
    }

    function testTransferName() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user1);
        vm.expectEmit(true, true, false, true);
        emit NameTransferred(user1, user2, "Alice");
        registry.transferName(user2);

        assertEq(registry.getNameByOwner(user1), "");
        assertEq(registry.getNameByOwner(user2), "Alice");
        assertEq(registry.getOwnerByName("Alice"), user2);
    }

    function testTransferFailsIfRecipientHasName() public {
        vm.prank(user1);
        registry.registerName("Alice");

        vm.prank(user2);
        registry.registerName("Bob");

        vm.prank(user1);
        vm.expectRevert("Recipient already has a name");
        registry.transferName(user2);
    }

    function testInvalidCharacters() public {
        vm.prank(user1);
        vm.expectRevert("Invalid character");
        registry.registerName("Alice!"); // '!' غير مسموح
    }

    function testMaxLengthExceeded() public {
        vm.prank(user1);
        string memory longName = "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890"; // > 32 chars
        vm.expectRevert("Name too long");
        registry.registerName(longName);
    }
}