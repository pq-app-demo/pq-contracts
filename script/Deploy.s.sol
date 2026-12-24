// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/PQVerify.sol";
import "../src/PQRegister.sol";
import "../src/SmartAccountFactory.sol";
import "../src/DemoERC20.sol";
import "../src/Sweeper.sol";

/// @notice Deploys for CHAIN_ID from .env. PQ_PRECOMPILE must be a precompile address already enabled on that chain's node.
contract Deploy is Script {
    address internal constant BSC_MLDSA65_PRECOMPILE = address(0x71);

    function run() external {
        uint256 chainId = vm.envUint("CHAIN_ID");
        require(block.chainid == chainId, "CHAIN_ID does not match RPC");
        string memory rpc = vm.envString("RPC_URL");
        string memory explorer = vm.envString("EXPLORER_URL");
        address precompile = vm.envAddress("PQ_PRECOMPILE");
        uint256 privateKey = vm.envUint("PRIVATE_KEY");
        if (chainId == 97) {
            require(precompile == BSC_MLDSA65_PRECOMPILE, "PQ_PRECOMPILE must be 0x71");
        }

        vm.startBroadcast(privateKey);

        PQVerify verify = new PQVerify(precompile);
        PQRegister register = new PQRegister();
        SmartAccountFactory factory = new SmartAccountFactory(address(register), address(verify));
        register.setFactory(address(factory));
        DemoERC20 token = new DemoERC20();
        Sweeper sweeper = new Sweeper(address(register));

        vm.stopBroadcast();

        console2.log("chainId", block.chainid);
        console2.log("rpc", rpc);
        console2.log("explorer", explorer);
        console2.log("PQVerify", address(verify));
        console2.log("PQRegister", address(register));
        console2.log("SmartAccountFactory", address(factory));
        console2.log("SmartAccountImplementation", factory.implementation());
        console2.log("DemoERC20", address(token));
        console2.log("Sweeper", address(sweeper));
    }
}
