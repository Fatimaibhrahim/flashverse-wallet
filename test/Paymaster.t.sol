// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Paymaster.sol";

contract PaymasterTest is Test {
    Paymaster paymaster;
    address owner;
    address user;

    function setUp() public {
        owner = address(this);
        user = address(0xBEEF);

        paymaster = new Paymaster();
    }

    // Deposit funds to contract
    function testDeposit() public {
        uint256 amount = 5 ether;
        paymaster.deposit{value: amount}();
        assertEq(address(paymaster).balance, amount);
        assertEq(paymaster.totalFunds(), amount);
    }

    // Withdraw funds as owner
    function testWithdraw() public {
        uint256 depositAmount = 5 ether;
        paymaster.deposit{value: depositAmount}();

        uint256 withdrawAmount = 3 ether;
        paymaster.withdraw(payable(owner), withdrawAmount);
        assertEq(address(paymaster).balance, depositAmount - withdrawAmount);
        assertEq(paymaster.totalFunds(), depositAmount - withdrawAmount);
    }

    // Set user tier and verify initial values
    function testSetUserTier() public {
        paymaster.setUserTier(user, 1 ether);
        (uint256 maxGas, uint256 usedGas, uint256 lastDay) = paymaster.userTiers(user);
        assertEq(maxGas, 1 ether);
        assertEq(usedGas, 0);
    }

    // Simulate validatePaymasterUserOp with EntryPoint
    function testValidateUserOp() public {
        paymaster.setUserTier(user, 1 ether);

        // Fake context for testing, normally called by EntryPoint
        bytes32 userOpHash = keccak256(abi.encode(user, 1000));
        (bytes memory context, uint256 validationData) = paymaster.validatePaymasterUserOp(
            Paymaster.UserOperation({
                sender: user,
                nonce: 0,
                initCode: "",
                callData: "",
                callGas: 0,
                verificationGas: 0,
                preVerificationGas: 0,
                maxFeePerGas: 0,
                maxPriorityFeePerGas: 0,
                paymaster: address(0),
                signature: ""
            }),
            userOpHash,
            0.5 ether
        );

        // Context must encode sender and gas cost
        (address ctxUser, uint256 maxCost) = abi.decode(context, (address, uint256));
        assertEq(ctxUser, user);
        assertEq(maxCost, 0.5 ether);
        assertEq(validationData, 0);
    }

    // PostOp updates user tier usage and totalFunds
    function testPostOp() public {
        paymaster.setUserTier(user, 1 ether);
        paymaster.deposit{value: 2 ether}();

        bytes memory context = abi.encode(user, 0.5 ether);

        paymaster.postOp(Paymaster.PostOpMode.opSucceeded, context, 0.5 ether);

        (, uint256 usedGas, ) = paymaster.userTiers(user);
        assertEq(usedGas, 0.5 ether);
        assertEq(paymaster.totalFunds(), 2 ether - 0.5 ether);
    }

    // Ensure daily limit is enforced
    function testDailyLimitExceeded() public {
        paymaster.setUserTier(user, 1 ether);
        paymaster.deposit{value: 2 ether}();

        bytes memory context = abi.encode(user, 0.7 ether);

        // First usage
        paymaster.postOp(Paymaster.PostOpMode.opSucceeded, context, 0.7 ether);

        // Second usage exceeds daily limit
        vm.expectRevert("Exceeds daily gas limit");
        paymaster.validatePaymasterUserOp(
            Paymaster.UserOperation({
                sender: user,
                nonce: 0,
                initCode: "",
                callData: "",
                callGas: 0,
                verificationGas: 0,
                preVerificationGas: 0,
                maxFeePerGas: 0,
                maxPriorityFeePerGas: 0,
                paymaster: address(0),
                signature: ""
            }),
            keccak256("dummy"),
            0.5 ether
        );
    }
}