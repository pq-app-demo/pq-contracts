// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/IntentHash.sol";

contract IntentHashTest is Test {
    function test_known_vector() public pure {
        (bytes32 innerHash, bytes32 digest) = IntentHash.compute(
            97,
            address(0x1111111111111111111111111111111111111111),
            address(0x2222222222222222222222222222222222222222),
            1,
            "",
            0,
            1700000000
        );
        assertEq(innerHash, 0x6d0edd0f676401e196709312e269d19564336e5bc730c81e5015d71c119619a3);
        assertEq(digest, 0x2161bf7b2f221489bdb722a3ab3e1743f7b92132f60e8f72b756f51a14a6ceff);
    }

    function test_digest_is_personal_sign_of_inner_hash() public pure {
        (bytes32 innerHash, bytes32 digest) = IntentHash.compute(
            97, address(0x1111), address(0x2222), 1, hex"abcd", 3, 99
        );
        bytes32 expected = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", innerHash));
        assertEq(digest, expected);
    }

    function test_each_field_changes_the_hash() public pure {
        (bytes32 base,) = IntentHash.compute(97, address(0x1111), address(0x2222), 1, "", 0, 10);
        (bytes32 otherChain,) = IntentHash.compute(56, address(0x1111), address(0x2222), 1, "", 0, 10);
        (bytes32 otherAccount,) = IntentHash.compute(97, address(0x3333), address(0x2222), 1, "", 0, 10);
        (bytes32 otherTarget,) = IntentHash.compute(97, address(0x1111), address(0x4444), 1, "", 0, 10);
        (bytes32 otherValue,) = IntentHash.compute(97, address(0x1111), address(0x2222), 2, "", 0, 10);
        (bytes32 otherData,) = IntentHash.compute(97, address(0x1111), address(0x2222), 1, hex"01", 0, 10);
        (bytes32 otherNonce,) = IntentHash.compute(97, address(0x1111), address(0x2222), 1, "", 1, 10);
        (bytes32 otherDeadline,) = IntentHash.compute(97, address(0x1111), address(0x2222), 1, "", 0, 11);

        assertTrue(base != otherChain);
        assertTrue(base != otherAccount);
        assertTrue(base != otherTarget);
        assertTrue(base != otherValue);
        assertTrue(base != otherData);
        assertTrue(base != otherNonce);
        assertTrue(base != otherDeadline);
    }
}
