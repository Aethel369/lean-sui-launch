# Devnet run

Wallet: a fresh ed25519 address in its own config dir (`SUI_CONFIG_DIR=~/.sui-devnet`), funded from the devnet
faucet. Package published with `sui client test-publish --build-env testnet Move --gas-budget 2000000000`.

Terms used: goal 1 SUI, per-wallet cap 2 SUI, closing time `now + 90 s`; one contribution of 1 SUI.

| step | digest |
|---|---|
| publish — package `0x745c7a2b105972fc323f2006377c7d7e372c573dad72a9f9ed3a1effc7168e79` | `4sWkgP5P9VJoJTK2EtvfytSMNPqDNGFttYtiTx6BRzEw` |
| `create(1000000000, 2000000000, now + 90000, 0x6)` — Presale `0x432ba0b162f7ea85c7ca611d27403782e0695a618f9e5696a58608aab12b56ad` (shared, initial version 8056368) | `2HpN1e7sueurWa7iKULNqvoGP81a8rai4uAVTTMF1K95` |
| `contribute(presale, 1 SUI, 0x6)` | `7FxFvoHCnYD31gEXD8N3ySy3wthU6rzUaLH7g4yRayQt` |
| `finalize(presale, 0x6)` after the close: total 1 SUI = goal → SUCCEEDED | `ERscp3pGw9FGL1qZSAzdW2ZyXPpdF1hj4YuJYpzRa9YQ` |
| `claim(presale)` by the creator: 1 SUI out as coin `0xf4652e1a917584201c954fc790f89b3be6c64d6d932f430740df1f01e057afe6` | `FRv3rcKB5WjpcJJdRLZn22y55XVL2f4gjQjsuXQgF4JQ` |

```
PL=0x745c7a2b105972fc323f2006377c7d7e372c573dad72a9f9ed3a1effc7168e79
sui client ptb --move-call $PL::presale::create 1000000000 2000000000 $CLOSES_MS @0x6 --gas-budget 400000000
sui client ptb --split-coins gas [1000000000] --assign e \
  --move-call $PL::presale::contribute @$PRESALE e.0 @0x6 --gas-budget 400000000
sleep 95
sui client ptb --move-call $PL::presale::finalize @$PRESALE @0x6 --gas-budget 400000000
sui client ptb --move-call $PL::presale::claim @$PRESALE --gas-budget 400000000
```

All five transactions: `status: success`; the creator's balance after the run is 5.93 SUI.
