// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/dev/MockPQPrecompile.sol";

contract MockPQPrecompileTest is Test {
    MockPQPrecompile internal precompile;

    function setUp() public {
        precompile = new MockPQPrecompile();
    }

    function test_default_pass_is_true() public view {
        assertTrue(precompile.pass());
        (bool ok, bytes memory res) = address(precompile).staticcall(hex"01");
        assertTrue(ok);
        assertEq(res.length, 32);
        assertTrue(abi.decode(res, (bool)));
    }

    function test_set_pass_changes_fallback_result() public {
        precompile.setPass(false);
        assertFalse(precompile.pass());

        (bool ok, bytes memory res) = address(precompile).staticcall("");
        assertTrue(ok);
        assertFalse(abi.decode(res, (bool)));

        precompile.setPass(true);
        (, res) = address(precompile).staticcall("");
        assertTrue(abi.decode(res, (bool)));
    }
}
