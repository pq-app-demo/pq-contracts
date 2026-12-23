// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/PQVerify.sol";
import "../src/PQRegister.sol";
import "../src/SmartAccountFactory.sol";
import "../src/DemoERC20.sol";
import "../src/Sweeper.sol";
import "../src/dev/MockPQPrecompile.sol";

/// @notice LOCAL_CHAIN_ID 31337 only. The stub precompile always returns true, to exercise the call path locally.
contract DeployLocal is Script {
    function run() external {
        uint256 chainId = vm.envUint("LOCAL_CHAIN_ID");
        require(chainId == 31337, "Local mock only");
        require(block.chainid == chainId, "LOCAL_CHAIN_ID does not match RPC");
        string memory rpc = vm.envString("LOCAL_RPC_URL");
        uint256 privateKey = vm.envUint("LOCAL_PRIVATE_KEY");

        vm.startBroadcast(privateKey);

        MockPQPrecompile precompile = new MockPQPrecompile();
        PQVerify verify = new PQVerify(address(precompile));
        PQRegister register = new PQRegister();
        SmartAccountFactory factory = new SmartAccountFactory(address(register), address(verify));
        register.setFactory(address(factory));
        DemoERC20 token = new DemoERC20();
        Sweeper sweeper = new Sweeper(address(register));

        vm.stopBroadcast();

        console2.log("chainId", block.chainid);
        console2.log("rpc", rpc);
        console2.log("MockPQPrecompile", address(precompile));
        console2.log("PQVerify", address(verify));
        console2.log("PQRegister", address(register));
        console2.log("SmartAccountFactory", address(factory));
        console2.log("SmartAccountImplementation", factory.implementation());
        console2.log("DemoERC20", address(token));
        console2.log("Sweeper", address(sweeper));
    }
}
