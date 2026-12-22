// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/PQVerify.sol";
import "../src/dev/MockPQPrecompile.sol";

contract RevertingPrecompile {
    fallback() external payable {
        revert("pq down");
    }
}

contract ShortReturnPrecompile {
    fallback(bytes calldata) external payable returns (bytes memory) {
        return hex"01";
    }
}

contract PQVerifyTest is Test {
    MockPQPrecompile internal precompile;
    PQVerify internal verifier;
    bytes internal pk;
    bytes internal sig;
    bytes32 internal hash = bytes32(uint256(7));

    function setUp() public {
        precompile = new MockPQPrecompile();
        verifier = new PQVerify(address(precompile));
        pk = new bytes(1952);
        sig = new bytes(3309);
    }

    function test_constructor_stores_precompile_and_rejects_zero() public {
        assertEq(verifier.pqPrecompile(), address(precompile));
        assertEq(verifier.ALGO_ML_DSA_65(), 1);

        vm.expectRevert(bytes("Invalid precompile"));
        new PQVerify(address(0));
    }

    function test_verify_returns_precompile_bool() public {
        assertTrue(verifier.verify(1, pk, sig, hash));

        precompile.setPass(false);
        assertFalse(verifier.verify(1, pk, sig, hash));
    }

    function test_unsupported_algorithm_reverts() public {
        vm.expectRevert(bytes("Unsupported PQ algorithm"));
        verifier.verify(2, pk, sig, hash);
    }

    function test_missing_reverting_or_short_precompile_returns_false() public {
        PQVerify missing = new PQVerify(address(0x1234));
        assertFalse(missing.verify(1, pk, sig, hash));

        PQVerify reverting = new PQVerify(address(new RevertingPrecompile()));
        assertFalse(reverting.verify(1, pk, sig, hash));

        PQVerify shortReturn = new PQVerify(address(new ShortReturnPrecompile()));
        assertFalse(shortReturn.verify(1, pk, sig, hash));
    }
}
