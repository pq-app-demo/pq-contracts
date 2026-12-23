# BSC Testnet deployment

Record of the Track B contracts deployed on 2026-12-22.

| Item | Value |
|---|---|
| Network | BSC Testnet |
| Chain ID | 97 |
| RPC | `https://bsc-testnet.publicnode.com` |
| Explorer | `https://testnet.bscscan.com` |
| Deployer | `0xA6e5966BcFaB29182B8028592f95865b6611DB35` |
| Compiler | solc `0.8.24`, optimizer runs `200`, `via_ir = true`, `evm_version = cancun` |

`PQ_PRECOMPILE` points at `MockPQPrecompile`. That stub returns a bool from `pass` and does not verify ML-DSA-65. `PQVerify` still STATICCALLs this address.

`IntentHash` is an internal library. It has no deployed address and no external ABI.

This redeploy stores the full ML-DSA public key on `SmartAccount.pqPubKey`. `execute` takes ECDSA and ML-DSA signatures only.

## Contracts

| Contract | Address | ABI |
|---|---|---|
| MockPQPrecompile | [`0x35e184BF640d72e8Dae095c845e07ee425dFA0B9`](https://testnet.bscscan.com/address/0x35e184BF640d72e8Dae095c845e07ee425dFA0B9) | [`abi/MockPQPrecompile.json`](abi/MockPQPrecompile.json) |
| PQVerify | [`0x4eED0878aD3C18a6D05652fD55015739361208B6`](https://testnet.bscscan.com/address/0x4eED0878aD3C18a6D05652fD55015739361208B6) | [`abi/PQVerify.json`](abi/PQVerify.json) |
| PQRegister | [`0xe83c6C6d4088d453E348c0C4054aC2f24B7B4122`](https://testnet.bscscan.com/address/0xe83c6C6d4088d453E348c0C4054aC2f24B7B4122) | [`abi/PQRegister.json`](abi/PQRegister.json) |
| SmartAccountFactory | [`0x2f7F848Cece532e63569B52DDc1053E640A4a519`](https://testnet.bscscan.com/address/0x2f7F848Cece532e63569B52DDc1053E640A4a519) | [`abi/SmartAccountFactory.json`](abi/SmartAccountFactory.json) |
| SmartAccount implementation | [`0x74380212c159Ea2563bE0248B376bD20D2EFab49`](https://testnet.bscscan.com/address/0x74380212c159Ea2563bE0248B376bD20D2EFab49) | [`abi/SmartAccount.json`](abi/SmartAccount.json) |
| DemoERC20 | [`0x42eFEd288d6dc55d49F35CaD70A2352f0Dd759f5`](https://testnet.bscscan.com/address/0x42eFEd288d6dc55d49F35CaD70A2352f0Dd759f5) | [`abi/DemoERC20.json`](abi/DemoERC20.json) |
| Sweeper | [`0xDdF296d7da64536f4C7B3DdbF8636AB58c5597df`](https://testnet.bscscan.com/address/0xDdF296d7da64536f4C7B3DdbF8636AB58c5597df) | [`abi/Sweeper.json`](abi/Sweeper.json) |

User accounts are EIP-1167 minimal proxies created later by `SmartAccountFactory.createAccount`. They use the `SmartAccount` ABI. The implementation above is locked and is not a user account.

## Transactions

| Step | Transaction | Block |
|---|---|---|
| Deploy PQVerify(`MockPQPrecompile`) | [`0x88534c77fa7f6db9546b4c098e0df64252fe9fdfd1a830d60d0937a3a05a7581`](https://testnet.bscscan.com/tx/0x88534c77fa7f6db9546b4c098e0df64252fe9fdfd1a830d60d0937a3a05a7581) | 149907376 |
| Deploy PQRegister | [`0x9082499da24c74e32c29b6dd4fc80218d5907d08ee4f69f5c01bd24bce13d0b1`](https://testnet.bscscan.com/tx/0x9082499da24c74e32c29b6dd4fc80218d5907d08ee4f69f5c01bd24bce13d0b1) | 149907383 |
| Deploy SmartAccountFactory, which also creates the SmartAccount implementation | [`0x663c3adb6c552186cf1e2e7f867745706d18ad42d607133b4b4906bd9de98e9c`](https://testnet.bscscan.com/tx/0x663c3adb6c552186cf1e2e7f867745706d18ad42d607133b4b4906bd9de98e9c) | 149907433 |
| PQRegister.setFactory(SmartAccountFactory) | [`0x30102bb2c357733d68901227d91892ac3e8a5ee1407284d46293bd9b7383c871`](https://testnet.bscscan.com/tx/0x30102bb2c357733d68901227d91892ac3e8a5ee1407284d46293bd9b7383c871) | 149907437 |
| Deploy DemoERC20 | [`0xeb236ea83ec82a48f7317dc7819b1addb4ab3311386eb4cd3f9adf96b33cdda9`](https://testnet.bscscan.com/tx/0xeb236ea83ec82a48f7317dc7819b1addb4ab3311386eb4cd3f9adf96b33cdda9) | 149907448 |
| Mint 20,000,000 PQD to deployer | [`0x5c259952170d5afca73304563812f6348bc2d35e07e93266668bcf654b093bf7`](https://testnet.bscscan.com/tx/0x5c259952170d5afca73304563812f6348bc2d35e07e93266668bcf654b093bf7) | 149907524 |
| Deploy Sweeper(`PQRegister`), added on 2026-12-23 | [`0x41827b37892044aa614307740ae58df146405830bc2c30ef9005d9b247c4367a`](https://testnet.bscscan.com/tx/0x41827b37892044aa614307740ae58df146405830bc2c30ef9005d9b247c4367a) | 150114061 |

## Wiring checked on chain

- `PQVerify.pqPrecompile` = `0x35e184BF640d72e8Dae095c845e07ee425dFA0B9`
- `PQRegister.factory` = `0x2f7F848Cece532e63569B52DDc1053E640A4a519`
- `SmartAccountFactory.pqRegister` = `0xe83c6C6d4088d453E348c0C4054aC2f24B7B4122`
- `SmartAccountFactory.pqVerifier` = `0x4eED0878aD3C18a6D05652fD55015739361208B6`
- `SmartAccountFactory.implementation` = `0x74380212c159Ea2563bE0248B376bD20D2EFab49`
- `Sweeper.register` = `0xe83c6C6d4088d453E348c0C4054aC2f24B7B4122`
- `DemoERC20.symbol` = `PQD`
- `DemoERC20.owner` = `0xA6e5966BcFaB29182B8028592f95865b6611DB35`
- `DemoERC20.balanceOf(deployer)` = `20000000` PQD

The previous factory at `0x397F310beCd3926761d9C409390d0EcfB0d58131` stored only `pqPubKeyHash` and required `pqPublicKey` on `execute`. It was replaced by this redeploy.
