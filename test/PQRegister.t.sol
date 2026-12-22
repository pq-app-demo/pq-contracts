// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/PQRegister.sol";

contract PQRegisterTest is Test {
    PQRegister internal register;
    address internal owner;
    address internal factory = address(0xFACA);
    address internal eoa = address(0xA11CE);
    address internal account = address(0xACC0);

    function setUp() public {
        owner = address(this);
        register = new PQRegister();
    }

    function test_deployer_is_owner_and_factory_starts_unset() public view {
        assertEq(register.owner(), owner);
        assertEq(register.factory(), address(0));
        assertEq(register.getSmartAccount(eoa), address(0));
        assertEq(register.getEoa(account), address(0));
    }

    function test_set_factory_once_by_owner() public {
        vm.expectEmit(true, false, false, true);
        emit PQRegister.FactorySet(factory);
        register.setFactory(factory);
        assertEq(register.factory(), factory);

        vm.expectRevert(bytes("Factory already set"));
        register.setFactory(address(0xBEEF));
    }

    function test_set_factory_rejects_outsider_and_zero() public {
        vm.prank(address(0xB0B));
        vm.expectRevert(bytes("Not owner"));
        register.setFactory(factory);

        vm.expectRevert(bytes("Invalid address"));
        register.setFactory(address(0));
        assertEq(register.factory(), address(0));
    }

    function test_register_writes_both_directions() public {
        register.setFactory(factory);

        vm.prank(factory);
        vm.expectEmit(true, true, false, true);
        emit PQRegister.AccountRegistered(eoa, account);
        register.register(eoa, account);

        assertEq(register.getSmartAccount(eoa), account);
        assertEq(register.getEoa(account), eoa);
        assertEq(register.eoaToAccount(eoa), account);
        assertEq(register.accountToEoa(account), eoa);
    }

    function test_register_rejects_non_factory_and_unset_factory() public {
        vm.prank(factory);
        vm.expectRevert(bytes("Not authorized"));
        register.register(eoa, account);

        register.setFactory(factory);
        vm.prank(owner);
        vm.expectRevert(bytes("Not authorized"));
        register.register(eoa, account);
    }

    function test_register_rejects_zero_and_overwrite() public {
        register.setFactory(factory);

        vm.prank(factory);
        vm.expectRevert(bytes("Invalid address"));
        register.register(address(0), account);

        vm.prank(factory);
        vm.expectRevert(bytes("Invalid address"));
        register.register(eoa, address(0));

        vm.prank(factory);
        register.register(eoa, account);

        vm.prank(factory);
        vm.expectRevert(bytes("Already registered"));
        register.register(eoa, address(0xACC1));

        vm.prank(factory);
        vm.expectRevert(bytes("Already registered"));
        register.register(address(0xA11CF), account);

        assertEq(register.getSmartAccount(eoa), account);
        assertEq(register.getEoa(account), eoa);
    }
}
