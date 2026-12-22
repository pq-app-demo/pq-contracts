// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./SmartAccount.sol";

interface IPQRegister {
    function register(address eoa, address smartAccount) external;
    function getSmartAccount(address eoa) external view returns (address);
}

/// @title SmartAccountFactory
/// @notice Clones SmartAccount as an EIP-1167 minimal proxy for each EOA and writes the registry immediately.
contract SmartAccountFactory {
    IPQRegister public immutable pqRegister;
    address public immutable pqVerifier;
    address public immutable implementation;

    event AccountCreated(address indexed eoa, address indexed smartAccount, uint8 pqAlgo);

    constructor(address register_, address verifier_) {
        require(register_ != address(0) && verifier_ != address(0), "Invalid address");
        pqRegister = IPQRegister(register_);
        pqVerifier = verifier_;
        implementation = address(new SmartAccount());
    }

    function computeAddress(address eoaOwner, uint8 pqAlgo, bytes calldata pqPublicKey, bytes32 salt)
        public
        view
        returns (address)
    {
        return _predict(_proxySalt(eoaOwner, pqAlgo, pqPublicKey, salt));
    }

    function createAccount(address eoaOwner, uint8 pqAlgo, bytes calldata pqPublicKey, bytes32 salt)
        external
        returns (address smartAccount)
    {
        require(msg.sender == eoaOwner, "Not authorized");
        require(eoaOwner != address(0), "Invalid address");
        require(pqAlgo == 1, "Unsupported PQ algorithm");
        require(pqPublicKey.length == 1952, "Invalid PQ public key");
        require(pqRegister.getSmartAccount(eoaOwner) == address(0), "Already registered");

        bytes32 proxySalt = _proxySalt(eoaOwner, pqAlgo, pqPublicKey, salt);
        smartAccount = _predict(proxySalt);
        require(smartAccount.code.length == 0, "Account exists");
        require(_clone(proxySalt) == smartAccount, "Account exists");

        SmartAccount(payable(smartAccount)).initialize(eoaOwner, pqAlgo, pqPublicKey, pqVerifier);
        pqRegister.register(eoaOwner, smartAccount);
        emit AccountCreated(eoaOwner, smartAccount, pqAlgo);
    }

    /// @dev The address commits to the EOA, algorithm, public key, and caller salt. The proxy bytecode itself only embeds the implementation address.
    function _proxySalt(address eoaOwner, uint8 pqAlgo, bytes calldata pqPublicKey, bytes32 salt)
        internal
        pure
        returns (bytes32)
    {
        return keccak256(abi.encode(eoaOwner, pqAlgo, pqPublicKey, salt));
    }

    function _clone(bytes32 salt) internal returns (address instance) {
        address impl = implementation;
        assembly {
            let ptr := mload(0x40)
            mstore(ptr, 0x3d602d80600a3d3981f3363d3d373d3d3d363d73000000000000000000000000)
            mstore(add(ptr, 0x14), shl(0x60, impl))
            mstore(add(ptr, 0x28), 0x5af43d82803e903d91602b57fd5bf30000000000000000000000000000000000)
            instance := create2(0, ptr, 0x37, salt)
        }
        require(instance != address(0), "Account exists");
    }

    function _predict(bytes32 salt) internal view returns (address predicted) {
        bytes32 bytecodeHash = keccak256(
            abi.encodePacked(
                hex"3d602d80600a3d3981f3363d3d373d3d3d363d73",
                implementation,
                hex"5af43d82803e903d91602b57fd5bf3"
            )
        );
        predicted = address(
            uint160(uint256(keccak256(abi.encodePacked(bytes1(0xff), address(this), salt, bytecodeHash))))
        );
    }
}
