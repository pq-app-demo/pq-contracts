// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/IntentHash.sol";
import "../src/SmartAccount.sol";

contract StubVerifier {
    bool public ok = true;

    function setOk(bool next) external {
        ok = next;
    }

    function verify(uint8, bytes calldata, bytes calldata, bytes32) external view returns (bool) {
        return ok;
    }
}

contract Rejector {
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

contract SmartAccountTest is Test {
    uint256 internal ownerPk = 0xA11CE;
    address internal owner;
    address internal bob = address(0xB0B);

    SmartAccount internal implementation;
    SmartAccount internal account;
    StubVerifier internal verifier;

    bytes internal pk;
    bytes internal pqSig;

    function setUp() public {
        owner = vm.addr(ownerPk);
        vm.deal(owner, 10 ether);

        implementation = new SmartAccount();
        verifier = new StubVerifier();
        account = SmartAccount(payable(_clone(address(implementation))));

        pk = new bytes(1952);
        pk[0] = 0x01;
        pqSig = new bytes(3309);
        pqSig[0] = 0x02;

        account.initialize(owner, 1, pk, address(verifier));
        vm.deal(address(account), 2 ether);
    }

    function test_implementation_is_locked() public {
        assertEq(implementation.eoaOwner(), address(1));
        vm.expectRevert(bytes("Already initialized"));
        implementation.initialize(owner, 1, pk, address(verifier));
    }

    function test_initialize_sets_owner_key_and_verifier() public view {
        assertEq(account.eoaOwner(), owner);
        assertEq(account.pqAlgo(), 1);
        assertEq(account.pqPubKeyHash(), keccak256(pk));
        assertEq(address(account.pqVerifier()), address(verifier));
        assertEq(account.nonce(), 0);
        assertEq(account.ALGO_ML_DSA_65(), 1);
        assertEq(account.ML_DSA_65_PK_LEN(), 1952);
        assertEq(account.ML_DSA_65_SIG_LEN(), 3309);
    }

    function test_initialize_rejects_bad_inputs_and_second_call() public {
        SmartAccount fresh = SmartAccount(payable(_clone(address(implementation))));

        vm.expectRevert(bytes("Invalid address"));
        fresh.initialize(address(0), 1, pk, address(verifier));

        vm.expectRevert(bytes("Invalid address"));
        fresh.initialize(owner, 1, pk, address(0));

        vm.expectRevert(bytes("Unsupported PQ algorithm"));
        fresh.initialize(owner, 2, pk, address(verifier));

        vm.expectRevert(bytes("Invalid PQ public key"));
        fresh.initialize(owner, 1, new bytes(32), address(verifier));

        fresh.initialize(owner, 1, pk, address(verifier));
        vm.expectRevert(bytes("Already initialized"));
        fresh.initialize(owner, 1, pk, address(verifier));
    }

    function test_receive_accepts_native_value() public {
        uint256 beforeBal = address(account).balance;
        vm.prank(owner);
        (bool ok,) = address(account).call{value: 0.3 ether}("");
        assertTrue(ok);
        assertEq(address(account).balance, beforeBal + 0.3 ether);
    }

    function test_hash_intent_matches_library() public view {
        bytes memory data = hex"abcdef";
        (bytes32 innerHash, bytes32 digest) = account.hashIntent(bob, 3, data, 99);
        (bytes32 expectedInner, bytes32 expectedDigest) =
            IntentHash.compute(block.chainid, address(account), bob, 3, data, 0, 99);
        assertEq(innerHash, expectedInner);
        assertEq(digest, expectedDigest);
    }

    function test_execute_moves_bnb_and_rejects_replay() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory ecdsaSig = _sign(ownerPk, bob, 0.4 ether, "", deadline);

        vm.expectEmit(true, false, false, true);
        emit SmartAccount.Executed(bob, 0.4 ether, "", 0);
        account.execute(bob, 0.4 ether, "", deadline, ecdsaSig, pk, pqSig);

        assertEq(bob.balance, 0.4 ether);
        assertEq(address(account).balance, 1.6 ether);
        assertEq(account.nonce(), 1);

        vm.expectRevert(bytes("Invalid ECDSA signature"));
        account.execute(bob, 0.4 ether, "", deadline, ecdsaSig, pk, pqSig);
        assertEq(account.nonce(), 1);
    }

    function test_deadline_boundary_and_expiry() public {
        bytes memory exactSig = _sign(ownerPk, bob, 0.1 ether, "", block.timestamp);
        account.execute(bob, 0.1 ether, "", block.timestamp, exactSig, pk, pqSig);
        assertEq(account.nonce(), 1);

        vm.expectRevert(bytes("Expired"));
        account.execute(bob, 0.1 ether, "", block.timestamp - 1, exactSig, pk, pqSig);
        assertEq(account.nonce(), 1);
    }

    function test_rejects_zero_target_wrong_key_and_bad_shapes() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory ecdsaSig = _sign(ownerPk, bob, 0, "", deadline);

        vm.expectRevert(bytes("Invalid address"));
        account.execute(address(0), 0, "", deadline, ecdsaSig, pk, pqSig);

        bytes memory wrongKey = pk;
        wrongKey[1] = 0x05;
        vm.expectRevert(bytes("Invalid PQ public key"));
        account.execute(bob, 0, "", deadline, ecdsaSig, wrongKey, pqSig);

        vm.expectRevert(bytes("Invalid PQ signature"));
        account.execute(bob, 0, "", deadline, ecdsaSig, pk, new bytes(32));

        vm.expectRevert(bytes("Invalid signature length"));
        account.execute(bob, 0, "", deadline, hex"11", pk, pqSig);

        bytes memory wrongEcdsa = _sign(2, bob, 0, "", deadline);
        vm.expectRevert(bytes("Invalid ECDSA signature"));
        account.execute(bob, 0, "", deadline, wrongEcdsa, pk, pqSig);

        verifier.setOk(false);
        vm.expectRevert(bytes("Invalid PQ signature"));
        account.execute(bob, 0, "", deadline, ecdsaSig, pk, pqSig);

        assertEq(account.nonce(), 0);
        assertEq(bob.balance, 0);
    }

    function test_accepts_recovery_id_zero_and_rejects_high_s() public {
        uint256 deadline = block.timestamp + 1 hours;
        (, bytes32 digest) = account.hashIntent(bob, 0.05 ether, "", deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerPk, digest);

        bytes memory lowV = abi.encodePacked(r, s, bytes1(v - 27));
        account.execute(bob, 0.05 ether, "", deadline, lowV, pk, pqSig);
        assertEq(account.nonce(), 1);

        (, bytes32 nextDigest) = account.hashIntent(bob, 0.05 ether, "", deadline);
        (uint8 v2, bytes32 r2, bytes32 s2) = vm.sign(ownerPk, nextDigest);
        uint256 n = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;
        bytes32 highS = bytes32(n - uint256(s2));
        uint8 flipped = v2 == 27 ? 28 : 27;
        bytes memory malleable = abi.encodePacked(r2, highS, bytes1(flipped));

        vm.expectRevert(bytes("Invalid ECDSA signature"));
        account.execute(bob, 0.05 ether, "", deadline, malleable, pk, pqSig);
        assertEq(account.nonce(), 1);
    }

    function test_cei_stops_reentrant_replay() public {
        ReenterTarget target = new ReenterTarget();
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory data = abi.encodeWithSelector(target.ping.selector);
        bytes memory ecdsaSig = _sign(ownerPk, address(target), 0.25 ether, data, deadline);
        target.arm(account, deadline, ecdsaSig, pk, pqSig);

        account.execute(address(target), 0.25 ether, data, deadline, ecdsaSig, pk, pqSig);

        assertEq(target.calls(), 1);
        assertEq(account.nonce(), 1);
        assertEq(address(target).balance, 0.25 ether);
        assertEq(address(account).balance, 1.75 ether);
    }

    function test_execution_bubbles_target_revert() public {
        Rejector rejector = new Rejector();
        uint256 deadline = block.timestamp + 1 hours;

        bytes memory data = abi.encodeWithSelector(Rejector.failWithString.selector);
        bytes memory ecdsaSig = _sign(ownerPk, address(rejector), 0, data, deadline);
        vm.expectRevert(bytes("nope"));
        account.execute(address(rejector), 0, data, deadline, ecdsaSig, pk, pqSig);

        bytes memory emptyData = abi.encodeWithSelector(Rejector.failEmpty.selector);
        bytes memory emptySig = _sign(ownerPk, address(rejector), 0, emptyData, deadline);
        vm.expectRevert(bytes("Execution failed"));
        account.execute(address(rejector), 0, emptyData, deadline, emptySig, pk, pqSig);
        assertEq(account.nonce(), 0);
    }

    function _clone(address impl) internal returns (address instance) {
        bytes memory code = abi.encodePacked(
            hex"3d602d80600a3d3981f3363d3d373d3d3d363d73", impl, hex"5af43d82803e903d91602b57fd5bf3"
        );
        assembly {
            instance := create(0, add(code, 0x20), mload(code))
        }
        require(instance != address(0), "clone failed");
    }

    function _sign(uint256 key, address target, uint256 value, bytes memory data, uint256 deadline)
        internal
        view
        returns (bytes memory)
    {
        (, bytes32 digest) = account.hashIntent(target, value, data, deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, digest);
        return abi.encodePacked(r, s, v);
    }
}
