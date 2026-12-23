// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/PQRegister.sol";
import "../src/Sweeper.sol";

/// @notice Adds Sweeper to an existing deployment. PQ_REGISTER must be the registry already in use.
contract DeploySweeper is Script {
    function run() external {
        require(block.chainid == vm.envUint("CHAIN_ID"), "CHAIN_ID does not match RPC");
        address register = vm.envAddress("PQ_REGISTER");
        require(PQRegister(register).factory() != address(0), "Registry has no factory");

        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));
        Sweeper sweeper = new Sweeper(register);
        vm.stopBroadcast();

        console2.log("chainId", block.chainid);
        console2.log("PQRegister", register);
        console2.log("Sweeper", address(sweeper));
    }
}
