// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Local Anvil precompile stub that returns an ABI bool from a switch.
///         It does not verify ML-DSA-65. BSC Testnet must point at the node's real PQ precompile.
///         `PQVerify` still only STATICCALLs. This is not track A, and it is not a fallback when verification fails.
contract MockPQPrecompile {
    bool public pass = true;

    function setPass(bool next) external {
        pass = next;
    }

    fallback(bytes calldata) external returns (bytes memory) {
        return abi.encode(pass);
    }
}
