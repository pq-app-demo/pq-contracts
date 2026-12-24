# BSC Testnet deployment

Record of the Track B contracts deployed on 2026-12-24.

| Item | Value |
|---|---|
| Network | BSC Testnet |
| Chain ID | 97 |
| RPC | `https://bsc-testnet.publicnode.com` |
| Explorer | `https://testnet.bscscan.com` |
| Deployer | `0xA6e5966BcFaB29182B8028592f95865b6611DB35` |
| Compiler | solc `0.8.24`, optimizer runs `200`, `via_ir = true`, `evm_version = cancun` |

`PQ_PRECOMPILE` points at the BEP-736 ML-DSA-65 precompile `0x71`. `PQVerify` STATICCALLs `publicKey || message || signature` (5,293 bytes) and accepts only a 32-byte result equal to `1`.

`IntentHash` is an internal library. It has no deployed address and no external ABI.

This redeploy stores the full ML-DSA public key on `SmartAccount.pqPubKey`. `execute` takes ECDSA and ML-DSA signatures only. Existing accounts from the 2026-12-22 mock deployment cannot be reused.

## Contracts

| Contract | Address | ABI |
|---|---|---|
| ML-DSA-65 precompile | [`0x0000000000000000000000000000000000000071`](https://testnet.bscscan.com/address/0x0000000000000000000000000000000000000071) | BEP-736 |
| PQVerify | [`0x801Bf600f74e2aAcD204a14c31D7Eb736008E3c7`](https://testnet.bscscan.com/address/0x801Bf600f74e2aAcD204a14c31D7Eb736008E3c7) | [`abi/PQVerify.json`](abi/PQVerify.json) |
| PQRegister | [`0x7AD025d237E0219Cf783609f3B099C53DEb04776`](https://testnet.bscscan.com/address/0x7AD025d237E0219Cf783609f3B099C53DEb04776) | [`abi/PQRegister.json`](abi/PQRegister.json) |
| SmartAccountFactory | [`0x4Aff64D2c1d91532dEDC23b532aB11E9252cfb9b`](https://testnet.bscscan.com/address/0x4Aff64D2c1d91532dEDC23b532aB11E9252cfb9b) | [`abi/SmartAccountFactory.json`](abi/SmartAccountFactory.json) |
| SmartAccount implementation | [`0xc709c4A4c576b79f8F0be285D904837ce2B79C7B`](https://testnet.bscscan.com/address/0xc709c4A4c576b79f8F0be285D904837ce2B79C7B) | [`abi/SmartAccount.json`](abi/SmartAccount.json) |
| DemoERC20 | [`0x91585057ae8FDD07e640716964E59b89651dE2C1`](https://testnet.bscscan.com/address/0x91585057ae8FDD07e640716964E59b89651dE2C1) | [`abi/DemoERC20.json`](abi/DemoERC20.json) |
| Sweeper | [`0x65c63De995900D978E24da6D55a9bc5eaFE9dA23`](https://testnet.bscscan.com/address/0x65c63De995900D978E24da6D55a9bc5eaFE9dA23) | [`abi/Sweeper.json`](abi/Sweeper.json) |

User accounts are EIP-1167 minimal proxies created later by `SmartAccountFactory.createAccount`. They use the `SmartAccount` ABI. The implementation above is locked and is not a user account.

## Transactions

| Step | Transaction | Block |
|---|---|---|
| Deploy PQVerify(`0x71`) | [`0xda81c49b46e8c731b40d235249a39139b698d87e9904efb4e76422bce8a3095c`](https://testnet.bscscan.com/tx/0xda81c49b46e8c731b40d235249a39139b698d87e9904efb4e76422bce8a3095c) | 150301554 |
| Deploy PQRegister | [`0x3f522d43883be7038a2646e8109442d8d37f2fac89e988dfbf3c8d46312f6258`](https://testnet.bscscan.com/tx/0x3f522d43883be7038a2646e8109442d8d37f2fac89e988dfbf3c8d46312f6258) | 150301557 |
| Deploy SmartAccountFactory, which also creates the SmartAccount implementation | [`0x4fd96225479c16b793c95a9cd9d3a6be5b5ee246e5eb165ea9beb1747a471cf8`](https://testnet.bscscan.com/tx/0x4fd96225479c16b793c95a9cd9d3a6be5b5ee246e5eb165ea9beb1747a471cf8) | 150301560 |
| PQRegister.setFactory(SmartAccountFactory) | [`0xeb951e975241dab75c55bd8b15df423776ae7d9036c387a72c90196960e437bd`](https://testnet.bscscan.com/tx/0xeb951e975241dab75c55bd8b15df423776ae7d9036c387a72c90196960e437bd) | 150301563 |
| Deploy DemoERC20 | [`0x033233a5e496edbd2be7feccd40ffb6f8261946796610d89019c5c3004391b53`](https://testnet.bscscan.com/tx/0x033233a5e496edbd2be7feccd40ffb6f8261946796610d89019c5c3004391b53) | 150301566 |
| Deploy Sweeper(`PQRegister`) | [`0xc4dcd5dd6b5a90ab94dd3dd4e44c45a03b8e9bc41537ff6fea22e70e8719614a`](https://testnet.bscscan.com/tx/0xc4dcd5dd6b5a90ab94dd3dd4e44c45a03b8e9bc41537ff6fea22e70e8719614a) | 150301572 |
| Mint 20,000,000 PQD to deployer | [`0x1843cf9271164be3cfb93b3b683217d01605eb6480548b685f7c28c6ed33a49c`](https://testnet.bscscan.com/tx/0x1843cf9271164be3cfb93b3b683217d01605eb6480548b685f7c28c6ed33a49c) | 150301642 |

## Wiring checked on chain

- `PQVerify.pqPrecompile` = `0x0000000000000000000000000000000000000071`
- `PQRegister.factory` = `0x4Aff64D2c1d91532dEDC23b532aB11E9252cfb9b`
- `SmartAccountFactory.pqRegister` = `0x7AD025d237E0219Cf783609f3B099C53DEb04776`
- `SmartAccountFactory.pqVerifier` = `0x801Bf600f74e2aAcD204a14c31D7Eb736008E3c7`
- `SmartAccountFactory.implementation` = `0xc709c4A4c576b79f8F0be285D904837ce2B79C7B`
- `Sweeper.register` = `0x7AD025d237E0219Cf783609f3B099C53DEb04776`
- `DemoERC20.symbol` = `PQD`
- `DemoERC20.owner` = `0xA6e5966BcFaB29182B8028592f95865b6611DB35`
- `DemoERC20.balanceOf(deployer)` = `20000000` PQD
- `PQVerify.verify` returns `true` for a valid ML-DSA-65 signature over a 32-byte digest, and `false` for a wrong digest or a short dummy input

The previous factory at `0x2f7F848Cece532e63569B52DDc1053E640A4a519` pointed `PQVerify` at `MockPQPrecompile`. It was replaced by this redeploy.
