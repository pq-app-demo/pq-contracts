// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PQRegister
/// @notice `<eoa, smart account>` 双向映射。
/// @dev 技术方案第 5 节要求先部署注册表，再部署工厂，最后授权工厂。
///      因此工厂地址不进构造函数，而由部署者调用一次 `setFactory`。
///      映射只允许工厂写入，避免 EOA 把查询路径绑到未审计合约上。
contract PQRegister {
    mapping(address => address) public eoaToAccount;
    mapping(address => address) public accountToEoa;

    address public factory;
    address public immutable owner;

    event AccountRegistered(address indexed eoa, address indexed smartAccount);
    event FactorySet(address indexed factory);

    constructor() {
        owner = msg.sender;
    }

    function setFactory(address nextFactory) external {
        require(msg.sender == owner, "Not owner");
        require(factory == address(0), "Factory already set");
        require(nextFactory != address(0), "Invalid address");
        factory = nextFactory;
        emit FactorySet(nextFactory);
    }

    function register(address eoa, address smartAccount) external {
        require(msg.sender == factory, "Not authorized");
        require(eoa != address(0) && smartAccount != address(0), "Invalid address");
        require(eoaToAccount[eoa] == address(0), "Already registered");
        require(accountToEoa[smartAccount] == address(0), "Already registered");

        eoaToAccount[eoa] = smartAccount;
        accountToEoa[smartAccount] = eoa;
        emit AccountRegistered(eoa, smartAccount);
    }

    function getSmartAccount(address eoa) external view returns (address) {
        return eoaToAccount[eoa];
    }

    function getEoa(address smartAccount) external view returns (address) {
        return accountToEoa[smartAccount];
    }
}
