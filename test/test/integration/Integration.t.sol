// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/SmartAccount.sol";
import "../src/Paymaster.sol";
import "../src/FlashIDRegistry.sol";
import "../src/RelayerRegistry.sol";
import "../src/TreasuryVault.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract TestToken is ERC20 {
    constructor() ERC20("Test Token", "TTK") {
        _mint(msg.sender, 1000 ether);
    }
}

contract IntegrationTest is Test {
    using SafeERC20 for IERC20;

    FlashIDRegistry flashID;
    RelayerRegistry relayerRegistry;
    TreasuryVault vault;
    Paymaster paymaster;
    TestToken token;

    SmartAccount sa1;
    SmartAccount sa2;
    address owner;
    address user1 = address(0x111);
    address user2 = address(0x222);
    address relayer1 = address(0x333);
    address relayer2 = address(0x444);

    event EtherDeposited(address indexed sender, uint256 amount);
    event EtherWithdrawn(address indexed to, uint256 amount);
    event TokenDeposited(address indexed sender, address indexed token, uint256 amount);
    event TokenWithdrawn(address indexed to, address indexed token, uint256 amount);
    event TokenSupported(address token);
    event TokenUnsupported(address token);
    event NameRegistered(address indexed user, string name);
    event NameTransferred(address indexed from, address indexed to, string name);
    event RelayerRegistered(address indexed relayer, uint256 stake);
    event RelayerDeregistered(address indexed relayer, uint256 returnedStake);
    event RelayerSlashed(address indexed relayer, uint256 amount);

    function setUp() public {
        owner = address(this);

        // Deploy contracts
        flashID = new FlashIDRegistry();
        relayerRegistry = new RelayerRegistry();
        vault = new TreasuryVault();
        paymaster = new Paymaster();
        token = new TestToken();

        // Deploy SmartAccounts
        sa1 = new SmartAccount(user1);
        sa2 = new SmartAccount(user2);

        // Support test token in Vault
        vault.supportToken(address(token));

        // Set daily caps
        vault.setDailyEtherCap(1 ether);
        //Note: The original code had a function that does not exist in the TreasuryVault.sol provided earlier.
        //vault.setDailyTokenCap(address(token), 50 ether);

        // Fund Paymaster
        vm.deal(owner, 1 ether);
        vm.prank(owner);
        (bool sent, ) = address(paymaster).call{value: 1 ether}("");
        require(sent, "Funding failed");

        // Assign user tiers
        paymaster.setUserTier(user1, 0.5 ether);
        paymaster.setUserTier(user2, 0.3 ether);
    }

    // -------------------------
    // FlashIDRegistry tests
    // -------------------------
    function testUserRegistration() public {
        vm.prank(user1);
        vm.expectEmit(true, false, false, true);
        emit NameRegistered(user1, "Alice");
        flashID.registerName("Alice");
        assertEq(flashID.getOwnerByName("Alice"), user1);

        vm.prank(user2);
        vm.expectEmit(true, false, false, true);
        emit NameRegistered(user2, "Bob");
        flashID.registerName("Bob");
        assertEq(flashID.getOwnerByName("Bob"), user2);

        // Duplicate name fails
        vm.prank(user2);
        vm.expectRevert("Name taken");
        flashID.registerName("Alice");
    }

    // -------------------------
    // RelayerRegistry tests
    // -------------------------
    function testRelayerFlow() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);
        vm.expectEmit(true, false, false, true);
        emit RelayerRegistered(relayer1, 1 ether);
        relayerRegistry.register{value: 1 ether}();
        assertTrue(relayerRegistry.isActive(relayer1));

        vm.deal(relayer2, 2 ether);
        vm.prank(relayer2);
        vm.expectEmit(true, false, false, true);
        emit RelayerRegistered(relayer2, 1 ether);
        relayerRegistry.register{value: 1 ether}();
        assertTrue(relayerRegistry.isActive(relayer2));

        // Partial slash
        vm.expectEmit(true, false, false, true);
        emit RelayerSlashed(relayer1, 0.5 ether);
        relayerRegistry.slash(relayer1, 0.5 ether);
        (, uint256 stake) = relayerRegistry.relayers(relayer1);
        assertEq(stake, 0.5 ether);

        // Deregister relayer2
        vm.prank(relayer2);
        vm.expectEmit(true, false, false, true);
        emit RelayerDeregistered(relayer2, 1 ether);
        relayerRegistry.deregister();
        assertTrue(!relayerRegistry.isActive(relayer2));
    }

    // -------------------------
    // Vault tests (Ether + Token)
    // -------------------------
    function testVaultFlow() public {
        // Ether deposit & withdraw
        vm.deal(user1, 1 ether);
        vm.prank(user1);
        vm.expectEmit(true, false, false, true);
        emit EtherDeposited(user1, 1 ether);
        vault.depositEther{value: 1 ether}();
        assertEq(address(vault).balance, 1 ether);

        vm.expectEmit(true, false, false, true);
        emit EtherWithdrawn(owner, 1 ether);
        vault.withdrawEther(payable(owner), 1 ether);
        assertEq(address(vault).balance, 0);

        // Token deposit & withdraw
        token.transfer(user1, 100 ether);
        vm.prank(user1);
        token.approve(address(vault), 50 ether);
        vm.prank(user1);
        vm.expectEmit(true, true, false, true);
        emit TokenDeposited(user1, address(token), 50 ether);
        vault.depositToken(address(token), 50 ether);
        assertEq(token.balanceOf(address(vault)), 50 ether);

        vm.expectEmit(true, true, false, true);
        emit TokenWithdrawn(owner, address(token), 50 ether);
        vault.withdrawToken(address(token), owner, 50 ether);
        assertEq(token.balanceOf(address(vault)), 0);

        // Daily cap check
        vm.deal(user1, 2 ether);
        vm.prank(user1);
        vault.depositEther{value: 1 ether}();
        vm.prank(user1);
        vault.withdrawEther(payable(owner), 1 ether);
        vm.expectRevert("Daily cap exceeded");
        vault.withdrawEther(payable(owner), 0.1 ether);
    }

    // -------------------------
    // Paymaster + SmartAccounts tests
    // -------------------------
    function testPaymasterFlow() public {
        // UserOperation 1
        Paymaster.UserOperation memory op1 = Paymaster.UserOperation({
            sender: user1,
            nonce: 0,
            initCode: "",
            callData: "",
            callGasLimit: 21000,
            verificationGasLimit: 100000,
            preVerificationGas: 21000,
            maxFeePerGas: 1 gwei,
            maxPriorityFeePerGas: 1 gwei,
            paymasterAndData: "",
            signature: ""
        });

        (bytes memory ctx1, uint256 val1) = paymaster.validatePaymasterUserOp(op1, keccak256("0x"), 0.1 ether);
        assertEq(val1, 0);
        paymaster.postOp(Paymaster.PostOpMode.opSucceeded, ctx1, 0.1 ether);
        assertEq(address(paymaster).balance, 0.9 ether);

        // UserOperation 2
        Paymaster.UserOperation memory op2 = Paymaster.UserOperation({
            sender: user2,
            nonce: 0,
            initCode: "",
            callData: "",
            callGasLimit: 21000,
            verificationGasLimit: 100000,
            preVerificationGas: 21000,
            maxFeePerGas: 1 gwei,
            maxPriorityFeePerGas: 1 gwei,
            paymasterAndData: "",
            signature: ""
        });

        (bytes memory ctx2, uint256 val2) = paymaster.validatePaymasterUserOp(op2, keccak256("0x"), 0.1 ether);
        assertEq(val2, 0);
        paymaster.postOp(Paymaster.PostOpMode.opSucceeded, ctx2, 0.1 ether);
        assertEq(address(paymaster).balance, 0.8 ether);
    }
}