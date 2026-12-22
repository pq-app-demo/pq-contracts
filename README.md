# pq-contracts

BSC Testnet 上的轨道 B 混合签名合约：`PQVerify`、`PQRegister`、`SmartAccountFactory`、`SmartAccount`。

执行顺序固定为 ECDSA 验签、`PQVerify` 对节点预编译做 `STATICCALL`、递增 `nonce` 后执行 `calldata`。任何一步失败都会整笔 `revert`。合约里没有 `Pending / Verified / Rejected`，也没有单签放行。

## 部署顺序

1. `PQVerify`，构造参数是节点已启用的 PQ 预编译地址。
2. `PQRegister`。
3. `SmartAccountFactory`，传入注册表和 `PQVerify`。
4. `PQRegister.setFactory(factory)`，只可设置一次。
5. 用户自己调用 `createAccount`。工厂用 EIP-1167 最小代理克隆 `SmartAccount`，初始化后写入双向映射。实现合约由工厂构造时部署，并在构造函数里锁定，不能再被初始化。

注册表只接受工厂写入，且一个 EOA 只能绑定一次。这样钱包弹窗不能把查询地址改到别的合约，陌生人也无法抢先用自己的 ML-DSA 公钥占用该 EOA。

## 本地测试

```bash
forge test
```

每个合约有独立测试文件：`IntentHash`、`PQRegister`、`PQVerify`、`SmartAccount`、`SmartAccountFactory`、`DemoERC20`、`MockPQPrecompile`。`TrackB.t.sol` 覆盖整条轨道 B 调用路径。

`src/dev/MockPQPrecompile.sol` 只用于测试和 chain id `31337`。它按开关返回布尔值，不验 ML-DSA-65。

```bash
cp .env.example .env
anvil
forge script script/DeployLocal.s.sol --rpc-url local --broadcast
```

`DeployLocal` 读取 `LOCAL_CHAIN_ID`、`LOCAL_RPC_URL` 和 `LOCAL_PRIVATE_KEY`。RPC 返回的 chain id 必须等于 `LOCAL_CHAIN_ID`，且该值只能是 `31337`。

## BSC Testnet

```bash
cp .env.example .env
# Fill in PRIVATE_KEY, PQ_PRECOMPILE, and BSCSCAN_API_KEY
forge script script/Deploy.s.sol \
  --rpc-url bsc_testnet \
  --broadcast \
  --slow
```

`foundry.toml` 的 `bsc_testnet` 端点读取 `RPC_URL`。`Deploy` 读取 `CHAIN_ID`、`RPC_URL`、`EXPLORER_URL`、`PRIVATE_KEY` 和 `PQ_PRECOMPILE`，并在 RPC 的 chain id 与 `CHAIN_ID` 不一致时停止。`PQ_PRECOMPILE` 留空时不要部署。预编译不存在时，`PQVerify.verify` 返回 `false`，`execute` 回滚。

开源验证。先把 `.env` 载入当前 shell，这样 `$CHAIN_ID` 和 `$PQ_PRECOMPILE` 才有值。`ETHERSCAN_API_URL` 和 `BSCSCAN_API_KEY` 由 Foundry 从 `.env` 读取：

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

`SmartAccount` 实现合约没有构造参数。用户账户是指向它的 45 字节最小代理，身份在 `initialize` 时写入代理存储。开源验证实现合约即可，代理按 EIP-1167 对照 `factory.implementation()`。

编译器：solc `0.8.24`，optimizer runs `200`，`via_ir = true`。开源验证需要带上同一套设置。

## 签名

`hashIntent` 返回：

- `innerHash = keccak256(abi.encode(chainId, account, target, value, data, nonce, deadline))`
- `digest = keccak256("\x19Ethereum Signed Message:\n32" || innerHash)`

MetaMask 对 32 字节 `innerHash` 做 `personal_sign`。ML-DSA-65 对 32 字节 `digest` 签名。公钥 1952 字节，签名 3309 字节。`initialize` 把完整公钥写入 `pqPubKey`。`execute` 只接收 ECDSA 签名和 ML-DSA 签名，验签时使用账户里保存的公钥。
