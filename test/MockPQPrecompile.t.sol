// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/dev/MockPQPrecompile.sol";

contract MockPQPrecompileTest is Test {
    MockPQPrecompile internal precompile;
    bytes internal packed;

    function setUp() public {
        precompile = new MockPQPrecompile();
        packed = abi.encodePacked(new bytes(1952), bytes32(uint256(7)), new bytes(3309));
    }

    function test_default_pass_is_true() public view {
        assertTrue(precompile.pass());
        (bool ok, bytes memory res) = address(precompile).staticcall(packed);
        assertTrue(ok);
        assertEq(res.length, 32);
        assertEq(abi.decode(res, (uint256)), 1);
    }

    function test_wrong_length_returns_zero() public view {
        (bool ok, bytes memory res) = address(precompile).staticcall(hex"01");
        assertTrue(ok);
        assertEq(abi.decode(res, (uint256)), 0);
    }

    function test_set_pass_changes_fallback_result() public {
        precompile.setPass(false);
        assertFalse(precompile.pass());

        (bool ok, bytes memory res) = address(precompile).staticcall(packed);
        assertTrue(ok);
        assertEq(abi.decode(res, (uint256)), 0);

        precompile.setPass(true);
        (, res) = address(precompile).staticcall(packed);
        assertEq(abi.decode(res, (uint256)), 1);
    }
}
