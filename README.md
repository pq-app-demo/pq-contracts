# pq-contracts

Track B hybrid-signature contracts on BSC Testnet: `PQVerify`, `PQRegister`, `SmartAccountFactory`, and `SmartAccount`.

Execution order is fixed: ECDSA verification, a `STATICCALL` from `PQVerify` to the node precompile, then increment `nonce` and run `calldata`. Any failed step reverts the whole transaction. The contracts have no `Pending / Verified / Rejected` states, and a single signature cannot authorize execution.

## Deployment order

1. `PQVerify`, with the PQ precompile address already enabled on the node.
2. `PQRegister`.
3. `SmartAccountFactory`, passing the registry and `PQVerify`.
4. `PQRegister.setFactory(factory)`, which can be set only once.
5. The user calls `createAccount`. The factory clones `SmartAccount` as an EIP-1167 minimal proxy, initializes it, and writes the bidirectional mapping. The factory deploys the implementation in its constructor and locks it there, so the implementation cannot be initialized.

The registry accepts writes only from the factory, and each EOA can bind only once. A wallet prompt therefore cannot point lookups at another contract, and a stranger cannot occupy that EOA first with their own ML-DSA public key.

## Local tests

```bash
forge test
```

Each contract has its own test file: `IntentHash`, `PQRegister`, `PQVerify`, `SmartAccount`, `SmartAccountFactory`, `DemoERC20`, and `MockPQPrecompile`. `TrackB.t.sol` covers the full Track B call path.

`src/dev/MockPQPrecompile.sol` is only for tests and chain id `31337`. It returns a boolean from a switch and does not verify ML-DSA-65.

```bash
cp .env.example .env
anvil
forge script script/DeployLocal.s.sol --rpc-url local --broadcast
```

`DeployLocal` reads `LOCAL_CHAIN_ID`, `LOCAL_RPC_URL`, and `LOCAL_PRIVATE_KEY`. The chain id returned by the RPC must equal `LOCAL_CHAIN_ID`, and that value can only be `31337`.

## BSC Testnet

```bash
cp .env.example .env
# Fill in PRIVATE_KEY, PQ_PRECOMPILE, and BSCSCAN_API_KEY
forge script script/Deploy.s.sol \
  --rpc-url bsc_testnet \
  --broadcast \
  --slow
```

The `bsc_testnet` endpoint in `foundry.toml` reads `RPC_URL`. `Deploy` reads `CHAIN_ID`, `RPC_URL`, `EXPLORER_URL`, `PRIVATE_KEY`, and `PQ_PRECOMPILE`, and stops if the RPC chain id does not match `CHAIN_ID`. Leave `PQ_PRECOMPILE` empty and do not deploy. If the precompile is missing, `PQVerify.verify` returns `false` and `execute` reverts.

Source verification. Load `.env` into the current shell first so `$CHAIN_ID` and `$PQ_PRECOMPILE` have values. Foundry reads `ETHERSCAN_API_URL` and `BSCSCAN_API_KEY` from `.env`:

```bash
set -a && source .env && set +a
forge verify-contract <address> src/PQVerify.sol:PQVerify \
  --chain $CHAIN_ID --constructor-args $(cast abi-encode "constructor(address)" $PQ_PRECOMPILE) \
  --watch
forge verify-contract <address> src/PQRegister.sol:PQRegister --chain $CHAIN_ID --watch
forge verify-contract <address> src/SmartAccountFactory.sol:SmartAccountFactory \
  --chain $CHAIN_ID --constructor-args $(cast abi-encode "constructor(address,address)" $REGISTER $VERIFY) \
  --watch
```

The `SmartAccount` implementation has no constructor arguments. User accounts are 45-byte minimal proxies that point at it, and identity is written to proxy storage in `initialize`. Verify the implementation contract. Match each proxy to `factory.implementation()` as EIP-1167.

Compiler: solc `0.8.24`, optimizer runs `200`, `via_ir = true`. Source verification needs the same settings.

## Signatures

`hashIntent` returns:

- `innerHash = keccak256(abi.encode(chainId, account, target, value, data, nonce, deadline))`
- `digest = keccak256("\x19Ethereum Signed Message:\n32" || innerHash)`

MetaMask `personal_sign`s the 32-byte `innerHash`. ML-DSA-65 signs the 32-byte `digest`. The public key is 1952 bytes and the signature is 3309 bytes. `initialize` stores the full public key in `pqPubKey`. `execute` accepts only the ECDSA signature and the ML-DSA signature, and verification uses the public key stored on the account.
