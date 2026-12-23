// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/DemoERC20.sol";
import "../src/PQRegister.sol";
import "../src/SmartAccountFactory.sol";
import "../src/Sweeper.sol";

/// @dev USDT-style token: `transferFrom` returns no data.
contract NoReturnToken {
    mapping(address => uint256) public balanceOf;

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function transferFrom(address from, address to, uint256 amount) external {
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
    }
}

contract FalseReturnToken {
    function balanceOf(address) external pure returns (uint256) {
        return 1 ether;
    }

    function transferFrom(address, address, uint256) external pure returns (bool) {
        return false;
    }
}

contract SweeperTest is Test {
    address internal owner = address(0xA11CE);
    address internal stranger = address(0xB0B);
    PQRegister internal register;
    SmartAccountFactory internal factory;
    DemoERC20 internal token;
    Sweeper internal sweeper;
    address internal account;

    function setUp() public {
        register = new PQRegister();
        factory = new SmartAccountFactory(address(register), address(0xBEEF));
        register.setFactory(address(factory));
        token = new DemoERC20();
        sweeper = new Sweeper(address(register));

        vm.prank(owner);
        account = factory.createAccount(owner, 1, new bytes(1952), bytes32(0));
    }

    function test_constructor_requires_a_contract() public {
        assertEq(address(sweeper.register()), address(register));
        vm.expectRevert(bytes("Invalid address"));
        new Sweeper(address(0));
        vm.expectRevert(bytes("Invalid address"));
        new Sweeper(stranger);
    }

    function test_anyone_can_sweep_but_only_into_the_registered_account() public {
        token.mint(owner, 7 ether);
        vm.prank(owner);
        token.approve(address(sweeper), type(uint256).max);

        vm.expectEmit(true, true, true, true);
        emit Sweeper.Swept(owner, address(token), account, 7 ether);
        vm.prank(stranger);
        assertEq(sweeper.sweep(owner, address(token)), 7 ether);

        assertEq(token.balanceOf(owner), 0);
        assertEq(token.balanceOf(account), 7 ether);
        assertEq(token.balanceOf(stranger), 0);
        assertEq(token.balanceOf(address(sweeper)), 0);
    }

    function test_one_approval_covers_later_deposits() public {
        vm.prank(owner);
        token.approve(address(sweeper), type(uint256).max);

        token.mint(owner, 1 ether);
        sweeper.sweep(owner, address(token));
        token.mint(owner, 2 ether);
        sweeper.sweep(owner, address(token));

        assertEq(token.balanceOf(account), 3 ether);
    }

    function test_rejects_unregistered_empty_and_unapproved() public {
        token.mint(stranger, 1 ether);
        vm.prank(stranger);
        token.approve(address(sweeper), type(uint256).max);
        vm.expectRevert(bytes("Not registered"));
        sweeper.sweep(stranger, address(token));

        vm.expectRevert(bytes("Nothing to sweep"));
        sweeper.sweep(owner, address(token));

        token.mint(owner, 2 ether);
        vm.expectRevert(bytes("Insufficient allowance"));
        sweeper.sweep(owner, address(token));

        vm.prank(owner);
        token.approve(address(sweeper), 1 ether);
        vm.expectRevert(bytes("Insufficient allowance"));
        sweeper.sweep(owner, address(token));
        assertEq(token.balanceOf(owner), 2 ether);
    }

    function test_revoking_stops_sweeps() public {
        token.mint(owner, 1 ether);
        vm.startPrank(owner);
        token.approve(address(sweeper), type(uint256).max);
        token.approve(address(sweeper), 0);
        vm.stopPrank();

        vm.expectRevert(bytes("Insufficient allowance"));
        sweeper.sweep(owner, address(token));
    }

    function test_non_standard_tokens() public {
        NoReturnToken quiet = new NoReturnToken();
        quiet.mint(owner, 5 ether);
        sweeper.sweep(owner, address(quiet));
        assertEq(quiet.balanceOf(account), 5 ether);

        address refusing = address(new FalseReturnToken());
        vm.expectRevert(bytes("Transfer failed"));
        sweeper.sweep(owner, refusing);

        vm.expectRevert();
        sweeper.sweep(owner, address(0xDEAD));
    }

    function testFuzz_moves_the_whole_balance(uint128 amount) public {
        vm.assume(amount != 0);
        token.mint(owner, amount);
        vm.prank(owner);
        token.approve(address(sweeper), amount);
        sweeper.sweep(owner, address(token));
        assertEq(token.balanceOf(owner), 0);
        assertEq(token.balanceOf(account), amount);
    }
}
