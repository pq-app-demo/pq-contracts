// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./IntentHash.sol";

interface IPQVerify {
    function verify(
        uint8 pqAlgo,
        bytes calldata pqPublicKey,
        bytes calldata pqSignature,
        bytes32 hash
    ) external view returns (bool);
}

/// @title SmartAccount
/// @notice Track B single-transaction atomic execution: ECDSA, then the PQ precompile, then increment nonce and run calldata.
///         There is no Pending / Verified / Rejected state. Failure reverts immediately, with no fallback.
contract SmartAccount {
    uint8 public constant ALGO_ML_DSA_65 = 1;
    uint256 public constant ML_DSA_65_PK_LEN = 1952;
    uint256 public constant ML_DSA_65_SIG_LEN = 3309;
    uint256 private constant SECP256K1_HALF_N =
        0x7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF5D576E7357A4501DDFE92F46681B20A0;

    address public eoaOwner;
    uint8 public pqAlgo;
    bytes32 public pqPubKeyHash;
    IPQVerify public pqVerifier;
    uint256 public nonce;

    event Executed(address indexed target, uint256 value, bytes data, uint256 nonce);

    /// @dev Locks the implementation itself. Proxy storage starts empty and the factory calls initialize.
    constructor() {
        eoaOwner = address(1);
    }

    function initialize(address owner_, uint8 pqAlgo_, bytes calldata pqPublicKey, address pqVerifier_) external {
        require(eoaOwner == address(0), "Already initialized");
        require(owner_ != address(0) && pqVerifier_ != address(0), "Invalid address");
        require(pqAlgo_ == ALGO_ML_DSA_65, "Unsupported PQ algorithm");
        require(pqPublicKey.length == ML_DSA_65_PK_LEN, "Invalid PQ public key");

        eoaOwner = owner_;
        pqAlgo = pqAlgo_;
        pqPubKeyHash = keccak256(pqPublicKey);
        pqVerifier = IPQVerify(pqVerifier_);
    }

    receive() external payable {}

    function hashIntent(address target, uint256 value, bytes calldata data, uint256 deadline)
        external
        view
        returns (bytes32 innerHash, bytes32 digest)
    {
        return _hashIntent(target, value, data, deadline);
    }

    function execute(
        address target,
        uint256 value,
        bytes calldata data,
        uint256 deadline,
        bytes calldata ecdsaSig,
        bytes calldata pqPublicKey,
        bytes calldata pqSignature
    ) external returns (bytes memory result) {
        require(block.timestamp <= deadline, "Expired");
        require(target != address(0), "Invalid address");
        require(keccak256(pqPublicKey) == pqPubKeyHash, "Invalid PQ public key");
        require(pqSignature.length == ML_DSA_65_SIG_LEN, "Invalid PQ signature");
        _verifySignatures(target, value, data, deadline, ecdsaSig, pqPublicKey, pqSignature);
        return _perform(target, value, data);
    }

    function _verifySignatures(
        address target,
        uint256 value,
        bytes calldata data,
        uint256 deadline,
        bytes calldata ecdsaSig,
        bytes calldata pqPublicKey,
        bytes calldata pqSignature
    ) internal view {
        (, bytes32 digest) = _hashIntent(target, value, data, deadline);
        require(_recoverSigner(digest, ecdsaSig) == eoaOwner, "Invalid ECDSA signature");
        require(pqVerifier.verify(pqAlgo, pqPublicKey, pqSignature, digest), "Invalid PQ signature");
    }

    /// @dev nonce increments before the external call, so a reentrant call sees the next intent.
    function _perform(address target, uint256 value, bytes calldata data) internal returns (bytes memory result) {
        uint256 currentNonce = nonce++;
        (bool success, bytes memory returnData) = target.call{value: value}(data);
        if (!success) {
            _bubble(returnData);
        }
        emit Executed(target, value, data, currentNonce);
        return returnData;
    }

    function _hashIntent(address target, uint256 value, bytes calldata data, uint256 deadline)
        internal
        view
        returns (bytes32 innerHash, bytes32 digest)
    {
        return IntentHash.compute(block.chainid, address(this), target, value, data, nonce, deadline);
    }

    function _recoverSigner(bytes32 digest, bytes calldata sig) internal pure returns (address) {
        require(sig.length == 65, "Invalid signature length");
        bytes32 r;
        bytes32 s;
        uint256 v;
        assembly {
            r := calldataload(sig.offset)
            s := calldataload(add(sig.offset, 32))
            v := shr(248, calldataload(add(sig.offset, 64)))
        }
        if (v < 27) {
            v += 27;
        }
        require(v == 27 || v == 28, "Invalid ECDSA signature");
        require(uint256(s) <= SECP256K1_HALF_N, "Invalid ECDSA signature");
        return ecrecover(digest, uint8(v), r, s);
    }

    function _bubble(bytes memory returnData) internal pure {
        if (returnData.length == 0) revert("Execution failed");
        assembly {
            revert(add(returnData, 0x20), mload(returnData))
        }
    }
}
