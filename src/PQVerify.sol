// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PQVerify
/// @notice Track B synchronous verification entry. It only STATICCALLs the node PQ precompile and has no off-chain receipt.
contract PQVerify {
    /// @notice 1 = ML-DSA-65 (FIPS 204). This baseline accepts no other algorithm.
    uint8 public constant ALGO_ML_DSA_65 = 1;

    address public immutable pqPrecompile;

    constructor(address precompile) {
        require(precompile != address(0), "Invalid precompile");
        pqPrecompile = precompile;
    }

    /// @notice Returns false if the precompile is missing, the call fails, or the result is not a bool. Callers must revert on false.
    function verify(
        uint8 pqAlgo,
        bytes calldata pqPublicKey,
        bytes calldata pqSignature,
        bytes32 hash
    ) external view returns (bool) {
        require(pqAlgo == ALGO_ML_DSA_65, "Unsupported PQ algorithm");

        (bool ok, bytes memory res) = pqPrecompile.staticcall(
            abi.encode(pqAlgo, pqPublicKey, pqSignature, hash)
        );
        if (!ok || res.length != 32) {
            return false;
        }
        return abi.decode(res, (bool));
    }
}
