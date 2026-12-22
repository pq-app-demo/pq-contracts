// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice 本地 Anvil 用的预编译桩，按开关返回 ABI bool。
///         它不验证 ML-DSA-65。BSC Testnet 必须指向节点真实 PQ 预编译。
///         `PQVerify` 仍然只做 STATICCALL，这里不是轨道 A，也不是失败后的降级路径。
contract MockPQPrecompile {
    bool public pass = true;

    function setPass(bool next) external {
        pass = next;
    }

    fallback(bytes calldata) external returns (bytes memory) {
        return abi.encode(pass);
    }
}
