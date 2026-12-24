// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Local Anvil stub that returns a BEP-736-style 32-byte result from a switch.
///         It does not verify ML-DSA-65. BSC Testnet must point at 0x71.
///         `PQVerify` still only STATICCALLs. This is not track A, and it is not a fallback when verification fails.
contract MockPQPrecompile {
    uint256 public constant INPUT_LEN = 5293;

    bool public pass = true;

    function setPass(bool next) external {
        pass = next;
    }

    fallback(bytes calldata input) external returns (bytes memory) {
        if (input.length != INPUT_LEN) {
            return abi.encode(uint256(0));
        }
        return abi.encode(pass ? uint256(1) : uint256(0));
    }
}
