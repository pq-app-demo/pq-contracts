// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/IntentHash.sol";
import "../src/PQRegister.sol";
import "../src/PQVerify.sol";
import "../src/SmartAccount.sol";
import "../src/SmartAccountFactory.sol";
import "../src/DemoERC20.sol";
import "../src/dev/MockPQPrecompile.sol";

contract RevertingPrecompile {
    fallback() external payable {
        revert("pq down");
    }
}

contract Rejector {
    error Nope();

    function failWithString() external pure {
        revert("nope");
    }

    function failEmpty() external payable {
        revert();
    }
}

contract ReenterTarget {
    uint256 public calls;
    bool internal armedOnce;
    SmartAccount public account;
    uint256 public deadline;
    bytes public ecdsaSig;
    bytes public pqPublicKey;
    bytes public pqSignature;

    function arm(
        SmartAccount account_,
        uint256 deadline_,
        bytes memory ecdsaSig_,
        bytes memory pqPublicKey_,
        bytes memory pqSignature_
    ) external {
        account = account_;
        deadline = deadline_;
        ecdsaSig = ecdsaSig_;
        pqPublicKey = pqPublicKey_;
        pqSignature = pqSignature_;
    }

    function ping() external payable {
        calls += 1;
        if (armedOnce) return;
        armedOnce = true;
        try account.execute(
            address(this), 0, abi.encodeWithSelector(this.ping.selector), deadline, ecdsaSig, pqPublicKey, pqSignature
        ) {} catch {}
    }
}

contract TrackBTest is Test {
    uint256 internal ownerPk = 0xA11CE;
    address internal owner;
    address internal bob = address(0xB0B);

    MockPQPrecompile internal precompile;
    PQVerify internal verifier;
    PQRegister internal register;
    SmartAccountFactory internal factory;
    DemoERC20 internal token;

    bytes internal pk;
    bytes internal pqSig;
    bytes32 internal salt = bytes32(uint256(1));

    function setUp() public {
        owner = vm.addr(ownerPk);
        vm.deal(owner, 100 ether);

        precompile = new MockPQPrecompile();
        verifier = new PQVerify(address(precompile));
        register = new PQRegister();
        factory = new SmartAccountFactory(address(register), address(verifier));
        register.setFactory(address(factory));
        token = new DemoERC20();

        pk = new bytes(1952);
        pk[0] = 0x01;
        pqSig = new bytes(3309);
        pqSig[0] = 0x02;
    }

    function test_intent_hash_vector() public pure {
        (bytes32 innerHash, bytes32 digest) = IntentHash.compute(
            97,
            address(0x1111111111111111111111111111111111111111),
            address(0x2222222222222222222222222222222222222222),
            1,
            "",
            0,
            1700000000
        );
        assertEq(innerHash, 0x6d0edd0f676401e196709312e269d19564336e5bc730c81e5015d71c119619a3);
        assertEq(digest, 0x2161bf7b2f221489bdb722a3ab3e1743f7b92132f60e8f72b756f51a14a6ceff);
    }

    function test_account_is_minimal_proxy() public {
        vm.prank(owner);
        address deployed = factory.createAccount(owner, 1, pk, salt);
        address impl = factory.implementation();
        bytes memory runtime = abi.encodePacked(
            hex"363d3d373d3d3d363d73", impl, hex"5af43d82803e903d91602b57fd5bf3"
        );
        assertEq(deployed.code, runtime);
        vm.expectRevert(bytes("Already initialized"));
        SmartAccount(payable(impl)).initialize(owner, 1, pk, address(verifier));
        vm.expectRevert(bytes("Already initialized"));
        SmartAccount(payable(deployed)).initialize(owner, 1, pk, address(verifier));
    }

    function test_create_account_registers_both_directions() public {
        address predicted = factory.computeAddress(owner, 1, pk, salt);
        vm.expectEmit(true, true, false, true);
        emit SmartAccountFactory.AccountCreated(owner, predicted, 1);

        vm.prank(owner);
        address deployed = factory.createAccount(owner, 1, pk, salt);

        assertEq(deployed, predicted);
        assertEq(register.getSmartAccount(owner), deployed);
        assertEq(register.getEoa(deployed), owner);
        assertEq(SmartAccount(payable(deployed)).eoaOwner(), owner);
        assertEq(SmartAccount(payable(deployed)).pqPubKeyHash(), keccak256(pk));
        assertEq(SmartAccount(payable(deployed)).nonce(), 0);
    }

    function test_create_account_rejects_stranger_and_second_binding() public {
        address stranger = vm.addr(2);
        vm.prank(stranger);
        vm.expectRevert(bytes("Not authorized"));
        factory.createAccount(owner, 1, pk, salt);

        vm.prank(owner);
        factory.createAccount(owner, 1, pk, salt);

        vm.prank(owner);
        vm.expectRevert(bytes("Already registered"));
        factory.createAccount(owner, 1, pk, bytes32(uint256(2)));
    }

    function test_register_is_factory_only_and_factory_is_set_once() public {
        vm.prank(owner);
        vm.expectRevert(bytes("Not authorized"));
        register.register(owner, address(0x1234));

        vm.expectRevert(bytes("Factory already set"));
        register.setFactory(address(factory));

        address outsider = vm.addr(3);
        vm.prank(outsider);
        vm.expectRevert(bytes("Not owner"));
        register.setFactory(address(0x1234));
    }

    function test_execute_moves_bnb_and_rejects_replay() public {
        SmartAccount account = _createFunded(2 ether);
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory ecdsaSig = _sign(account, bob, 0.4 ether, "", deadline);

        vm.prank(owner);
        account.execute(bob, 0.4 ether, "", deadline, ecdsaSig, pk, pqSig);

        assertEq(bob.balance, 0.4 ether);
        assertEq(address(account).balance, 1.6 ether);
        assertEq(account.nonce(), 1);

        vm.prank(owner);
        vm.expectRevert(bytes("Invalid ECDSA signature"));
        account.execute(bob, 0.4 ether, "", deadline, ecdsaSig, pk, pqSig);
        assertEq(account.nonce(), 1);
        assertEq(bob.balance, 0.4 ether);
    }

    function test_execute_transfers_erc20_from_smart_account() public {
        SmartAccount account = _createFunded(0);
        vm.prank(owner);
        token.faucet();
        vm.prank(owner);
        token.transfer(address(account), 25 ether);

        bytes memory data = abi.encodeWithSignature("transfer(address,uint256)", bob, 7 ether);
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory ecdsaSig = _sign(account, address(token), 0, data, deadline);

        vm.prank(owner);
        account.execute(address(token), 0, data, deadline, ecdsaSig, pk, pqSig);

        assertEq(token.balanceOf(bob), 7 ether);
        assertEq(token.balanceOf(address(account)), 18 ether);
        assertEq(token.balanceOf(owner), 75 ether);
    }

    function test_deadline_boundary_and_expiry() public {
        SmartAccount account = _createFunded(1 ether);
        bytes memory exactSig = _sign(account, bob, 0.1 ether, "", block.timestamp);
        vm.prank(owner);
        account.execute(bob, 0.1 ether, "", block.timestamp, exactSig, pk, pqSig);
        assertEq(account.nonce(), 1);

        uint256 expired = block.timestamp - 1;
        vm.prank(owner);
        vm.expectRevert(bytes("Expired"));
        account.execute(bob, 0.1 ether, "", expired, exactSig, pk, pqSig);
        assertEq(account.nonce(), 1);
    }

    function test_wrong_pubkey_ecdsa_and_pq_do_not_change_nonce() public {
        SmartAccount account = _createFunded(1 ether);
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory ecdsaSig = _sign(account, bob, 0.2 ether, "", deadline);

        bytes memory wrongKey = pk;
        wrongKey[1] = 0x05;
        vm.prank(owner);
        vm.expectRevert(bytes("Invalid PQ public key"));
        account.execute(bob, 0.2 ether, "", deadline, ecdsaSig, wrongKey, pqSig);

        bytes memory wrongEcdsa = _signWith(uint256(2), account, bob, 0.2 ether, "", deadline);
        vm.prank(owner);
        vm.expectRevert(bytes("Invalid ECDSA signature"));
        account.execute(bob, 0.2 ether, "", deadline, wrongEcdsa, pk, pqSig);

        precompile.setPass(false);
        vm.prank(owner);
        vm.expectRevert(bytes("Invalid PQ signature"));
        account.execute(bob, 0.2 ether, "", deadline, ecdsaSig, pk, pqSig);

        assertEq(account.nonce(), 0);
        assertEq(bob.balance, 0);
    }

    function test_missing_or_reverting_precompile_reverts_without_fallback() public {
        uint256 deadline = block.timestamp + 1 hours;

        PQVerify missing = new PQVerify(address(0x1234));
        SmartAccount missingAccount = _createWithVerifier(address(missing), bytes32(uint256(2)));
        bytes memory missingSig = _sign(missingAccount, bob, 0, "", deadline);
        vm.prank(owner);
        vm.expectRevert(bytes("Invalid PQ signature"));
        missingAccount.execute(bob, 0, "", deadline, missingSig, pk, pqSig);
        assertEq(missingAccount.nonce(), 0);

        PQVerify reverting = new PQVerify(address(new RevertingPrecompile()));
        SmartAccount revertingAccount = _createWithVerifier(address(reverting), bytes32(uint256(3)));
        bytes memory revertingSig = _sign(revertingAccount, bob, 0, "", deadline);
        vm.prank(owner);
        vm.expectRevert(bytes("Invalid PQ signature"));
        revertingAccount.execute(bob, 0, "", deadline, revertingSig, pk, pqSig);
        assertEq(revertingAccount.nonce(), 0);
    }

    function test_unsupported_algorithm_and_bad_signature_shapes() public {
        vm.expectRevert(bytes("Unsupported PQ algorithm"));
        verifier.verify(2, pk, pqSig, bytes32(uint256(1)));

        SmartAccount account = _createFunded(1 ether);
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory ecdsaSig = _sign(account, bob, 0, "", deadline);

        bytes memory shortPq = new bytes(32);
        vm.prank(owner);
        vm.expectRevert(bytes("Invalid PQ signature"));
        account.execute(bob, 0, "", deadline, ecdsaSig, pk, shortPq);

        vm.prank(owner);
        vm.expectRevert(bytes("Invalid signature length"));
        account.execute(bob, 0, "", deadline, hex"11", pk, pqSig);
        assertEq(account.nonce(), 0);
    }

    function test_accepts_recovery_id_zero_and_rejects_high_s() public {
        SmartAccount account = _createFunded(1 ether);
        uint256 deadline = block.timestamp + 1 hours;
        (, bytes32 digest) = account.hashIntent(bob, 0.05 ether, "", deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPk, digest);

        bytes memory lowV = abi.encodePacked(r, s, bytes1(v - 27));
        vm.prank(owner);
        account.execute(bob, 0.05 ether, "", deadline, lowV, pk, pqSig);
        assertEq(account.nonce(), 1);

        (, bytes32 nextDigest) = account.hashIntent(bob, 0.05 ether, "", deadline);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(ownerPk, nextDigest);
        uint256 n = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;
        bytes32 highS = bytes32(n - uint256(s2));
        uint8 flipped = v2 == 27 ? 28 : 27;
        bytes memory malleable = abi.encodePacked(r2, highS, bytes1(flipped));

        vm.prank(owner);
        vm.expectRevert(bytes("Invalid ECDSA signature"));
        account.execute(bob, 0.05 ether, "", deadline, malleable, pk, pqSig);
        assertEq(account.nonce(), 1);
    }

    function test_cei_stops_reentrant_replay() public {
        SmartAccount account = _createFunded(1 ether);
        ReenterTarget target = new ReenterTarget();
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory data = abi.encodeWithSelector(target.ping.selector);
        bytes memory ecdsaSig = _sign(account, address(target), 0.25 ether, data, deadline);
        target.arm(account, deadline, ecdsaSig, pk, pqSig);

        vm.prank(owner);
        account.execute(address(target), 0.25 ether, data, deadline, ecdsaSig, pk, pqSig);

        assertEq(target.calls(), 1);
        assertEq(account.nonce(), 1);
        assertEq(address(target).balance, 0.25 ether);
        assertEq(address(account).balance, 0.75 ether);
    }

    function test_execution_bubbles_target_revert() public {
        SmartAccount account = _createFunded(1 ether);
        Rejector rejector = new Rejector();
        uint256 deadline = block.timestamp + 1 hours;

        bytes memory data = abi.encodeWithSelector(Rejector.failWithString.selector);
        bytes memory ecdsaSig = _sign(account, address(rejector), 0, data, deadline);
        vm.prank(owner);
        vm.expectRevert(bytes("nope"));
        account.execute(address(rejector), 0, data, deadline, ecdsaSig, pk, pqSig);

        bytes memory emptyData = abi.encodeWithSelector(Rejector.failEmpty.selector);
        bytes memory emptySig = _sign(account, address(rejector), 0, emptyData, deadline);
        vm.prank(owner);
        vm.expectRevert(bytes("Execution failed"));
        account.execute(address(rejector), 0, emptyData, deadline, emptySig, pk, pqSig);
        assertEq(account.nonce(), 0);
    }

    function test_hash_intent_matches_library_for_live_account() public {
        SmartAccount account = _createFunded(0);
        bytes memory data = hex"abcdef";
        (bytes32 innerHash, bytes32 digest) = account.hashIntent(bob, 3, data, 99);
        (bytes32 expectedInner, bytes32 expectedDigest) =
            IntentHash.compute(block.chainid, address(account), bob, 3, data, 0, 99);
        assertEq(innerHash, expectedInner);
        assertEq(digest, expectedDigest);
    }

    function _createWithVerifier(address verifier_, bytes32 nextSalt) internal returns (SmartAccount account) {
        PQRegister localRegister = new PQRegister();
        SmartAccountFactory localFactory = new SmartAccountFactory(address(localRegister), verifier_);
        localRegister.setFactory(address(localFactory));
        vm.prank(owner);
        address deployed = localFactory.createAccount(owner, 1, pk, nextSalt);
        account = SmartAccount(payable(deployed));
    }

    function _createFunded(uint256 amount) internal returns (SmartAccount account) {
        vm.prank(owner);
        address deployed = factory.createAccount(owner, 1, pk, salt);
        account = SmartAccount(payable(deployed));
        if (amount > 0) {
            vm.prank(owner);
            (bool ok,) = address(account).call{value: amount}("");
            assertTrue(ok);
        }
    }

    function _sign(SmartAccount account, address target, uint256 value, bytes memory data, uint256 deadline)
        internal
        view
        returns (bytes memory)
    {
        return _signWith(ownerPk, account, target, value, data, deadline);
    }

    function _signWith(
        uint256 key,
        SmartAccount account,
        address target,
        uint256 value,
        bytes memory data,
        uint256 deadline
    ) internal view returns (bytes memory) {
        (, bytes32 digest) = account.hashIntent(target, value, data, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, digest);
        return abi.encodePacked(r, s, v);
    }
}
