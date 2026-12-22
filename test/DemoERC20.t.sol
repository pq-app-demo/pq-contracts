// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/DemoERC20.sol";

contract DemoERC20Test is Test {
    DemoERC20 internal token;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    function setUp() public {
        token = new DemoERC20();
    }

    function test_metadata() public view {
        assertEq(token.name(), "PQ Demo Token");
        assertEq(token.symbol(), "PQD");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), 0);
        assertEq(token.owner(), address(this));
    }

    function test_owner_can_mint() public {
        vm.expectEmit(true, true, false, true);
        emit DemoERC20.Transfer(address(0), alice, 20_000_000 ether);
        token.mint(alice, 20_000_000 ether);

        assertEq(token.balanceOf(alice), 20_000_000 ether);
        assertEq(token.totalSupply(), 20_000_000 ether);
    }

    function test_mint_rejects_non_owner_and_zero_recipient() public {
        vm.prank(alice);
        vm.expectRevert(bytes("Not owner"));
        token.mint(alice, 1 ether);

        vm.expectRevert(bytes("Invalid address"));
        token.mint(address(0), 1 ether);

        assertEq(token.totalSupply(), 0);
    }

    function test_faucet_mints_once() public {
        vm.prank(alice);
        vm.expectEmit(true, true, false, true);
        emit DemoERC20.Transfer(address(0), alice, 100 ether);
        token.faucet();

        assertEq(token.balanceOf(alice), 100 ether);
        assertEq(token.totalSupply(), 100 ether);
        assertTrue(token.claimed(alice));

        vm.prank(alice);
        vm.expectRevert(bytes("Already claimed"));
        token.faucet();
        assertEq(token.balanceOf(alice), 100 ether);
    }

    function test_transfer_moves_balance() public {
        vm.prank(alice);
        token.faucet();

        vm.prank(alice);
        vm.expectEmit(true, true, false, true);
        emit DemoERC20.Transfer(alice, bob, 7 ether);
        assertTrue(token.transfer(bob, 7 ether));

        assertEq(token.balanceOf(alice), 93 ether);
        assertEq(token.balanceOf(bob), 7 ether);
    }

    function test_transfer_rejects_zero_recipient_and_insufficient_balance() public {
        vm.prank(alice);
        token.faucet();

        vm.prank(alice);
        vm.expectRevert(bytes("Invalid address"));
        token.transfer(address(0), 1 ether);

        vm.prank(alice);
        vm.expectRevert(bytes("Insufficient balance"));
        token.transfer(bob, 101 ether);

        assertEq(token.balanceOf(alice), 100 ether);
        assertEq(token.balanceOf(bob), 0);
    }

    function test_approve_and_transfer_from() public {
        vm.prank(alice);
        token.faucet();

        vm.prank(alice);
        vm.expectEmit(true, true, false, true);
        emit DemoERC20.Approval(alice, bob, 10 ether);
        assertTrue(token.approve(bob, 10 ether));
        assertEq(token.allowance(alice, bob), 10 ether);

        vm.prank(bob);
        assertTrue(token.transferFrom(alice, bob, 4 ether));
        assertEq(token.balanceOf(alice), 96 ether);
        assertEq(token.balanceOf(bob), 4 ether);
        assertEq(token.allowance(alice, bob), 6 ether);

        vm.prank(bob);
        vm.expectRevert(bytes("Insufficient allowance"));
        token.transferFrom(alice, bob, 7 ether);
    }

    function test_infinite_allowance_is_not_reduced() public {
        vm.prank(alice);
        token.faucet();

        vm.prank(alice);
        token.approve(bob, type(uint256).max);

        vm.prank(bob);
        token.transferFrom(alice, bob, 3 ether);

        assertEq(token.allowance(alice, bob), type(uint256).max);
        assertEq(token.balanceOf(bob), 3 ether);
    }
}
