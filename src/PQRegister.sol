// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title PQRegister
/// @notice Bidirectional mapping between an EOA and its smart account.
/// @dev Section 5 of the design requires deploying the registry first, then the factory, then authorizing the factory.
///      The factory address is therefore not a constructor argument; the deployer calls `setFactory` once.
///      Only the factory may write the mapping, so an EOA cannot point lookups at an unaudited contract.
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
