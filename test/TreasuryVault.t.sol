// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/TreasuryVault.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract TestToken is ERC20 {
    constructor() ERC20("Test Token", "TTK") {
        _mint(msg.sender, 1000 ether);
    }
}

contract TreasuryVaultTest is Test {
    TreasuryVault vault;
    TestToken token;
    address owner;
    address user;

    function setUp() public {
        owner = address(this);
        user = address(0x123);
        vault = new TreasuryVault();
        token = new TestToken();
    }

    // -------------------------
    // Ether tests
    // -------------------------
    function testDepositEther() public {
        vm.deal(user, 1 ether);
        vm.prank(user);
        vault.depositEther{value: 1 ether}();
        assertEq(address(vault).balance, 1 ether);
    }

    function testWithdrawEther() public {
        vm.deal(user, 1 ether);
        vm.prank(user);
        vault.depositEther{value: 1 ether}();
        vault.withdrawEther(payable(owner), 1 ether);
        assertEq(address(vault).balance, 0);
    }

    function testDailyCap() public {
        vault.setDailyEtherCap(1 ether);
        vm.deal(user, 2 ether);
        vm.prank(user);
        vault.depositEther{value: 2 ether}();
        vault.withdrawEther(payable(owner), 0.6 ether);
        vm.expectRevert("Daily cap exceeded");
        vault.withdrawEther(payable(owner), 0.5 ether);
    }

    // -------------------------
    // ERC20 tests
    // -------------------------
    function testSupportAndDepositToken() public {
        vault.supportToken(address(token));
        token.transfer(user, 100 ether);
        vm.prank(user);
        token.approve(address(vault), 50 ether);
        vault.depositToken(address(token), 50 ether);
        assertEq(token.balanceOf(address(vault)), 50 ether);
    }

    function testWithdrawToken() public {
        vault.supportToken(address(token));
        token.transfer(address(vault), 100 ether);
        vault.withdrawToken(address(token), owner, 50 ether);
        assertEq(token.balanceOf(address(vault)), 50 ether);
    }

    function testWithdrawFailsIfNotOwner() public {
        vm.prank(user);
        vm.expectRevert("Ownable: caller is not the owner");
        vault.withdrawEther(payable(user), 1 ether);
    }
}