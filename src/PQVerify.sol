// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PQVerify
/// @notice 轨道 B 的同步验签入口。只 STATICCALL 节点 PQ 预编译，没有链下回执。
contract PQVerify {
    /// @notice 1 = ML-DSA-65 (FIPS 204)。本基线不接受其他算法。
    uint8 public constant ALGO_ML_DSA_65 = 1;

    address public immutable pqPrecompile;

    constructor(address precompile) {
        require(precompile != address(0), "Invalid precompile");
        pqPrecompile = precompile;
    }

    /// @notice 预编译缺失、返回失败或结果不是 bool 时返回 false。调用方必须据此 revert。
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
