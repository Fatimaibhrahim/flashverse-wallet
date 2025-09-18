// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/RelayerRegistry.sol";

contract RelayerRegistryTest is Test {
    RelayerRegistry registry;
    address owner;
    address relayer1;
    address relayer2;
    address nonOwner;

    event RelayerRegistered(address indexed relayer, uint256 stake);
    event RelayerDeregistered(address indexed relayer, uint256 returnedStake);
    event RelayerSlashed(address indexed relayer, uint256 amount);
    event MinStakeUpdated(uint256 newMinStake);

    function setUp() public {
        owner = address(this);
        relayer1 = address(0xAAA);
        relayer2 = address(0xBBB);
        nonOwner = address(0xCCC);

        registry = new RelayerRegistry();
    }

    // -------------------------
    // Register Tests
    // -------------------------
    function testRegisterRelayer() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);

        vm.expectEmit(true, false, false, true);
        emit RelayerRegistered(relayer1, 1 ether);

        registry.register{value: 1 ether}();
        assertTrue(registry.isActive(relayer1));

        address[] memory active = registry.getActiveRelayers();
        assertEq(active.length, 1);
        assertEq(active[0], relayer1);
    }

    function testRegisterFailsWithLowStake() public {
        vm.deal(relayer2, 0.5 ether);
        vm.prank(relayer2);
        vm.expectRevert("Insufficient stake");
        registry.register{value: 0.5 ether}();
    }

    function testRegisterTwiceFails() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);
        registry.register{value: 1 ether}();

        vm.prank(relayer1);
        vm.expectRevert("Already registered");
        registry.register{value: 1 ether}();
    }

    // -------------------------
    // Deregister Tests
    // -------------------------
    function testDeregisterRelayer() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);
        registry.register{value: 1 ether}();

        vm.prank(relayer1);
        vm.expectEmit(true, false, false, true);
        emit RelayerDeregistered(relayer1, 1 ether);

        vm.prank(relayer1);
        registry.deregister();
        assertTrue(!registry.isActive(relayer1));

        address[] memory active = registry.getActiveRelayers();
        assertEq(active.length, 0);
    }

    function testDeregisterFailsIfNotRegistered() public {
        vm.prank(relayer2);
        vm.expectRevert("Not registered");
        registry.deregister();
    }

    // -------------------------
    // Slashing Tests
    // -------------------------
    function testSlashRelayerPartial() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);
        registry.register{value: 1 ether}();

        vm.expectEmit(true, false, false, true);
        emit RelayerSlashed(relayer1, 0.5 ether);

        registry.slash(relayer1, 0.5 ether);

        RelayerRegistry.Relayer memory r = registry.relayers(relayer1);
        assertEq(r.stake, 0.5 ether);
        assertTrue(registry.isActive(relayer1));
    }

    function testSlashRelayerToZero() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);
        registry.register{value: 1 ether}();

        vm.expectEmit(true, false, false, true);
        emit RelayerSlashed(relayer1, 1 ether);
        vm.expectEmit(true, false, false, true);
        emit RelayerDeregistered(relayer1, 0);

        registry.slash(relayer1, 1 ether);

        RelayerRegistry.Relayer memory r = registry.relayers(relayer1);
        assertEq(r.stake, 0);
        assertTrue(!registry.isActive(relayer1));

        address[] memory active = registry.getActiveRelayers();
        assertEq(active.length, 0);
    }

    function testSlashFailsIfInactive() public {
        vm.expectRevert("Relayer inactive");
        registry.slash(relayer2, 1 ether);
    }

    function testSlashFailsIfAmountTooHigh() public {
        vm.deal(relayer1, 2 ether);
        vm.prank(relayer1);
        registry.register{value: 1 ether}();

        vm.expectRevert("Invalid slash amount");
        registry.slash(relayer1, 2 ether);
    }

    // -------------------------
    // minStake Tests
    // -------------------------
    function testSetMinStakeByOwner() public {
        uint256 newMin = 2 ether;
        vm.expectEmit(false, false, false, true);
        emit MinStakeUpdated(newMin);
        registry.setMinStake(newMin);
        assertEq(registry.minStake(), newMin);
    }

    function testSetMinStakeFailsForNonOwner() public {
        vm.prank(nonOwner);
        vm.expectRevert("Ownable: caller is not the owner");
        registry.setMinStake(2 ether);
    }

    // -------------------------
    // Active Relayers Array Tests
    // -------------------------
    function testActiveRelayersArray() public {
        vm.deal(relayer1, 2 ether);
        vm.deal(relayer2, 2 ether);

        vm.prank(relayer1);
        registry.register{value: 1 ether}();

        vm.prank(relayer2);
        registry.register{value: 1 ether}();

        address[] memory active = registry.getActiveRelayers();
        assertEq(active.length, 2);

        vm.prank(relayer1);
        registry.deregister();

        active = registry.getActiveRelayers();
        assertEq(active.length, 1);
        assertEq(active[0], relayer2);
    }
}