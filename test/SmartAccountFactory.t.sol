// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/PQRegister.sol";
import "../src/SmartAccount.sol";
import "../src/SmartAccountFactory.sol";

contract SmartAccountFactoryTest is Test {
    address internal owner;
    PQRegister internal register;
    SmartAccountFactory internal factory;
    address internal verifier = address(0xBEEF);
    bytes internal pk;
    bytes32 internal salt = bytes32(uint256(1));

    function setUp() public {
        owner = vm.addr(0xA11CE);
        register = new PQRegister();
        factory = new SmartAccountFactory(address(register), verifier);
        register.setFactory(address(factory));

        pk = new bytes(1952);
        pk[0] = 0x01;
    }

    function test_constructor_deploys_locked_implementation() public {
        assertEq(address(factory.pqRegister()), address(register));
        assertEq(factory.pqVerifier(), verifier);

        address impl = factory.implementation();
        assertTrue(impl != address(0));
        assertEq(SmartAccount(payable(impl)).eoaOwner(), address(1));

        vm.expectRevert(bytes("Invalid address"));
        new SmartAccountFactory(address(0), verifier);

        vm.expectRevert(bytes("Invalid address"));
        new SmartAccountFactory(address(register), address(0));
    }

    function test_compute_address_commits_to_owner_key_and_salt() public view {
        address predicted = factory.computeAddress(owner, 1, pk, salt);
        assertEq(predicted, factory.computeAddress(owner, 1, pk, salt));

        bytes memory otherKey = pk;
        otherKey[1] = 0x09;
        assertTrue(predicted != factory.computeAddress(owner, 1, otherKey, salt));
        assertTrue(predicted != factory.computeAddress(owner, 1, pk, bytes32(uint256(2))));
        assertTrue(predicted != factory.computeAddress(address(0xB0B), 1, pk, salt));
    }

    function test_create_account_clones_initializes_and_registers() public {
        address predicted = factory.computeAddress(owner, 1, pk, salt);
        address impl = factory.implementation();
        bytes memory runtime = abi.encodePacked(
            hex"363d3d373d3d3d363d73", impl, hex"5af43d82803e903d91602b57fd5bf3"
        );

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit SmartAccountFactory.AccountCreated(owner, predicted, 1);
        address deployed = factory.createAccount(owner, 1, pk, salt);

        assertEq(deployed, predicted);
        assertEq(deployed.code, runtime);
        assertEq(register.getSmartAccount(owner), deployed);
        assertEq(register.getEoa(deployed), owner);

        SmartAccount account = SmartAccount(payable(deployed));
        assertEq(account.eoaOwner(), owner);
        assertEq(account.pqAlgo(), 1);
        assertEq(account.pqPubKeyHash(), keccak256(pk));
        assertEq(address(account.pqVerifier()), verifier);
        assertEq(account.nonce(), 0);

        vm.expectRevert(bytes("Already initialized"));
        account.initialize(owner, 1, pk, verifier);
    }

    function test_create_account_rejects_stranger_bad_inputs_and_second_binding() public {
        vm.prank(address(0xB0B));
        vm.expectRevert(bytes("Not authorized"));
        factory.createAccount(owner, 1, pk, salt);

        vm.prank(owner);
        vm.expectRevert(bytes("Unsupported PQ algorithm"));
        factory.createAccount(owner, 2, pk, salt);

        vm.prank(owner);
        vm.expectRevert(bytes("Invalid PQ public key"));
        factory.createAccount(owner, 1, new bytes(16), salt);

        vm.prank(owner);
        factory.createAccount(owner, 1, pk, salt);

        vm.prank(owner);
        vm.expectRevert(bytes("Already registered"));
        factory.createAccount(owner, 1, pk, bytes32(uint256(2)));
    }

    function test_create_account_rejects_occupied_predicted_address() public {
        address predicted = factory.computeAddress(owner, 1, pk, salt);
        vm.etch(predicted, hex"00");

        vm.prank(owner);
        vm.expectRevert(bytes("Account exists"));
        factory.createAccount(owner, 1, pk, salt);
        assertEq(register.getSmartAccount(owner), address(0));
    }
}
