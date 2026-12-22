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

## Contracts

| Contract | Address | ABI |
|---|---|---|
| MockPQPrecompile | [`0x35e184BF640d72e8Dae095c845e07ee425dFA0B9`](https://testnet.bscscan.com/address/0x35e184BF640d72e8Dae095c845e07ee425dFA0B9) | [`abi/MockPQPrecompile.json`](abi/MockPQPrecompile.json) |
| PQVerify | [`0x4291be7129b1405A60029cb40fD6BA211F72E2eE`](https://testnet.bscscan.com/address/0x4291be7129b1405A60029cb40fD6BA211F72E2eE) | [`abi/PQVerify.json`](abi/PQVerify.json) |
| PQRegister | [`0x31E82D4f843158A0da42740707Dfc883f1be1885`](https://testnet.bscscan.com/address/0x31E82D4f843158A0da42740707Dfc883f1be1885) | [`abi/PQRegister.json`](abi/PQRegister.json) |
| SmartAccountFactory | [`0x397F310beCd3926761d9C409390d0EcfB0d58131`](https://testnet.bscscan.com/address/0x397F310beCd3926761d9C409390d0EcfB0d58131) | [`abi/SmartAccountFactory.json`](abi/SmartAccountFactory.json) |
| SmartAccount implementation | [`0x995B4cb6cC6f6E0b3a50BD6E6a9E2f081aC47561`](https://testnet.bscscan.com/address/0x995B4cb6cC6f6E0b3a50BD6E6a9E2f081aC47561) | [`abi/SmartAccount.json`](abi/SmartAccount.json) |
| DemoERC20 | [`0x5e89299A2e1C251422Bf82642aBd69f9D175C800`](https://testnet.bscscan.com/address/0x5e89299A2e1C251422Bf82642aBd69f9D175C800) | [`abi/DemoERC20.json`](abi/DemoERC20.json) |

User accounts are EIP-1167 minimal proxies created later by `SmartAccountFactory.createAccount`. They use the `SmartAccount` ABI. The implementation above is locked and is not a user account.

## Transactions

| Step | Transaction | Block |
|---|---|---|
| Deploy MockPQPrecompile | [`0xb9d893a1775c02fa8b9c2223beea7c041f6d69905cb7a469752c794c94d2a744`](https://testnet.bscscan.com/tx/0xb9d893a1775c02fa8b9c2223beea7c041f6d69905cb7a469752c794c94d2a744) | 149882215 |
| Deploy PQVerify(`MockPQPrecompile`) | [`0x26b36dc0aaf764185e7499d1ed3bd8e2b255de1435ccad111615d4e7a2855713`](https://testnet.bscscan.com/tx/0x26b36dc0aaf764185e7499d1ed3bd8e2b255de1435ccad111615d4e7a2855713) | 149882270 |
| Deploy PQRegister | [`0x4064504dd5c1ec818b312d15ea4d09dfaa974db08d7c47f19466f1c5f9f51cc8`](https://testnet.bscscan.com/tx/0x4064504dd5c1ec818b312d15ea4d09dfaa974db08d7c47f19466f1c5f9f51cc8) | 149882277 |
| Deploy SmartAccountFactory, which also creates the SmartAccount implementation | [`0x90d2a932f320840a25efaf4802669f7c4899f4d4fdb2992b81cba2eda9df1764`](https://testnet.bscscan.com/tx/0x90d2a932f320840a25efaf4802669f7c4899f4d4fdb2992b81cba2eda9df1764) | 149882283 |
| PQRegister.setFactory(SmartAccountFactory) | [`0x18159fd6e9aa870e6cf2c3bfeb11ca88e372853327668b00db6f6a3a602aeb8d`](https://testnet.bscscan.com/tx/0x18159fd6e9aa870e6cf2c3bfeb11ca88e372853327668b00db6f6a3a602aeb8d) | 149882286 |
| Deploy DemoERC20 | [`0xe064aa00cdcda530979e92d6c32cd2a9a2bd5ccec908bed0e5e262200a8080f7`](https://testnet.bscscan.com/tx/0xe064aa00cdcda530979e92d6c32cd2a9a2bd5ccec908bed0e5e262200a8080f7) | 149882292 |
| Redeploy DemoERC20 with owner mint | [`0x622143266a2e74dec8c9181c696db493c502301d55e923d8ceb0ff56d19c5280`](https://testnet.bscscan.com/tx/0x622143266a2e74dec8c9181c696db493c502301d55e923d8ceb0ff56d19c5280) | 149888262 |
| Mint 20,000,000 PQD to deployer | [`0xd4a86580276ae310043bc63c28e4c4752eed049d879c21986031c8d6dbf15590`](https://testnet.bscscan.com/tx/0xd4a86580276ae310043bc63c28e4c4752eed049d879c21986031c8d6dbf15590) | 149888279 |

## Wiring checked on chain

- `PQVerify.pqPrecompile` = `0x35e184BF640d72e8Dae095c845e07ee425dFA0B9`
- `PQRegister.factory` = `0x397F310beCd3926761d9C409390d0EcfB0d58131`
- `SmartAccountFactory.pqRegister` = `0x31E82D4f843158A0da42740707Dfc883f1be1885`
- `SmartAccountFactory.pqVerifier` = `0x4291be7129b1405A60029cb40fD6BA211F72E2eE`
- `SmartAccountFactory.implementation` = `0x995B4cb6cC6f6E0b3a50BD6E6a9E2f081aC47561`
- `DemoERC20.symbol` = `PQD`
- `DemoERC20.owner` = `0xA6e5966BcFaB29182B8028592f95865b6611DB35`
- `DemoERC20.balanceOf(deployer)` = `20000000` PQD

The first DemoERC20 at `0x28093a90dCe7BCD3Bf55997cBC67187F107Bac66` had no mint function. It was replaced by the redeploy above.
