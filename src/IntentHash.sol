// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Track B transaction intent digest. ECDSA and ML-DSA-65 sign the same digest.
library IntentHash {
    function compute(
        uint256 chainId,
        address account,
        address target,
        uint256 value,
        bytes memory data,
        uint256 nonce,
        uint256 deadline
    ) internal pure returns (bytes32 innerHash, bytes32 digest) {
        innerHash = keccak256(abi.encode(chainId, account, target, value, data, nonce, deadline));
        digest = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", innerHash));
    }
}
