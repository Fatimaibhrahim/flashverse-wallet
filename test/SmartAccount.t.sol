// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/SmartAccount.sol";

contract SmartAccountTest is Test {
    SmartAccount account;
    address owner;

    function setUp() public {
        owner = address(this);
        account = new SmartAccount();
    }

    function testDeposit() public {
        payable(address(account)).transfer(1 ether);
        assertEq(address(account).balance, 1 ether);
    }

    function testExecuteTransaction() public {
        address receiver = address(0x123);
        vm.prank(owner);
        account.executeTransaction(receiver, 0, "");
    }

    function testNonceIncrements() public {
        uint256 nonceBefore = account.getNonce();
        address receiver = address(0x123);
        vm.prank(owner);
        account.executeTransaction(receiver, 0, "");
        assertEq(account.getNonce(), nonceBefore + 1);
    }

    function testDailyLimit() public {
        account.updateDailyLimit(1 ether);
        vm.prank(owner);
        account.executeTransaction(address(0x456), 0.5 ether, "");
        vm.prank(owner);
        account.executeTransaction(address(0x456), 0.5 ether, "");
        vm.expectRevert("Daily limit exceeded");
        vm.prank(owner);
        account.executeTransaction(address(0x456), 0.1 ether, "");
    }
}