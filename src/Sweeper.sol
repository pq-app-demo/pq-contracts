// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface ISweepRegister {
    function getSmartAccount(address eoa) external view returns (address);
}

interface ISweepToken {
    function balanceOf(address account) external view returns (uint256);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

/// @title Sweeper
/// @notice Moves ERC-20 tokens received by an EOA into the smart account registered for that EOA.
///         The EOA opts in per token with `approve(sweeper, amount)` and opts out with `approve(sweeper, 0)`.
/// @dev Anyone may call `sweep`. The destination always comes from PQRegister, which binds each EOA once,
///      so a caller can choose when tokens move but never where they go. No owner, no upgrade path, no custody.
contract Sweeper {
    ISweepRegister public immutable register;

    event Swept(address indexed eoa, address indexed token, address indexed smartAccount, uint256 amount);

    constructor(address register_) {
        require(register_.code.length != 0, "Invalid address");
        register = ISweepRegister(register_);
    }

    /// @notice Moves the full token balance of `eoa`. Reverts if the allowance does not cover it.
    function sweep(address eoa, address token) external returns (uint256 amount) {
        address smartAccount = register.getSmartAccount(eoa);
        require(smartAccount != address(0), "Not registered");

        amount = ISweepToken(token).balanceOf(eoa);
        require(amount != 0, "Nothing to sweep");

        _safeTransferFrom(token, eoa, smartAccount, amount);
        emit Swept(eoa, token, smartAccount, amount);
    }

    /// @dev Accepts tokens that return nothing on success. `balanceOf` above already proved the token has code.
    function _safeTransferFrom(address token, address from, address to, uint256 amount) internal {
        (bool ok, bytes memory data) = token.call(abi.encodeCall(ISweepToken.transferFrom, (from, to, amount)));
        if (!ok) {
            if (data.length == 0) revert("Transfer failed");
            assembly {
                revert(add(data, 0x20), mload(data))
            }
        }
        require(data.length == 0 || abi.decode(data, (bool)), "Transfer failed");
    }
}
