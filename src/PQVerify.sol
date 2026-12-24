// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PQVerify
/// @notice Track B synchronous verification entry. It only STATICCALLs the node PQ precompile and has no off-chain receipt.
contract PQVerify {
    /// @notice 1 = ML-DSA-65 (FIPS 204). This baseline accepts no other algorithm.
    uint8 public constant ALGO_ML_DSA_65 = 1;
    uint256 public constant ML_DSA_65_PK_LEN = 1952;
    uint256 public constant ML_DSA_65_SIG_LEN = 3309;

    address public immutable pqPrecompile;

    constructor(address precompile) {
        require(precompile != address(0), "Invalid precompile");
        pqPrecompile = precompile;
    }

    /// @notice Returns false if the precompile is missing, the call fails, the input length is wrong, or the result is not 1.
    ///         Callers must revert on false. BEP-736 input is publicKey || message || signature.
    function verify(
        uint8 pqAlgo,
        bytes calldata pqPublicKey,
        bytes calldata pqSignature,
        bytes32 hash
    ) external view returns (bool) {
        require(pqAlgo == ALGO_ML_DSA_65, "Unsupported PQ algorithm");
        if (pqPublicKey.length != ML_DSA_65_PK_LEN || pqSignature.length != ML_DSA_65_SIG_LEN) {
            return false;
        }

        (bool ok, bytes memory res) = pqPrecompile.staticcall(
            abi.encodePacked(pqPublicKey, hash, pqSignature)
        );
        if (!ok || res.length != 32) {
            return false;
        }
        return abi.decode(res, (uint256)) == 1;
    }
}
