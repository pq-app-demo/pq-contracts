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

contract TwoReturnPrecompile {
    fallback(bytes calldata) external payable returns (bytes memory) {
        return abi.encode(uint256(2));
    }
}

contract PackedLengthPrecompile {
    fallback(bytes calldata input) external payable returns (bytes memory) {
        return abi.encode(input.length == 5293 ? uint256(1) : uint256(0));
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
        assertEq(verifier.ML_DSA_65_PK_LEN(), 1952);
        assertEq(verifier.ML_DSA_65_SIG_LEN(), 3309);

        vm.expectRevert(bytes("Invalid precompile"));
        new PQVerify(address(0));
    }

    function test_verify_returns_precompile_result() public {
        assertTrue(verifier.verify(1, pk, sig, hash));

        precompile.setPass(false);
        assertFalse(verifier.verify(1, pk, sig, hash));
    }

    function test_verify_sends_bep736_packed_input() public {
        PQVerify packed = new PQVerify(address(new PackedLengthPrecompile()));
        assertTrue(packed.verify(1, pk, sig, hash));
    }

    function test_verify_rejects_wrong_key_or_signature_length() public view {
        assertFalse(verifier.verify(1, new bytes(1951), sig, hash));
        assertFalse(verifier.verify(1, pk, new bytes(3308), hash));
        assertFalse(verifier.verify(1, new bytes(0), new bytes(0), hash));
    }

    function test_unsupported_algorithm_reverts() public {
        vm.expectRevert(bytes("Unsupported PQ algorithm"));
        verifier.verify(2, pk, sig, hash);
    }

    function test_missing_reverting_short_or_nonzero_precompile_returns_false() public {
        PQVerify missing = new PQVerify(address(0x1234));
        assertFalse(missing.verify(1, pk, sig, hash));

        PQVerify reverting = new PQVerify(address(new RevertingPrecompile()));
        assertFalse(reverting.verify(1, pk, sig, hash));

        PQVerify shortReturn = new PQVerify(address(new ShortReturnPrecompile()));
        assertFalse(shortReturn.verify(1, pk, sig, hash));

        PQVerify two = new PQVerify(address(new TwoReturnPrecompile()));
        assertFalse(two.verify(1, pk, sig, hash));
    }
}
