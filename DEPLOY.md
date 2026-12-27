# Deployment

## Sui testnet (persistent publication)

Package `0x608398e64d8f9f498b5d18b4920ff5be333272d5c00219e2a600be6ca0174f6b` (`launch::presale`), published with
`sui client publish --gas-budget 2000000000 --json Move` from the wallet
`0x7003bfe6b3a34f2cc9b1e5333a96b3d435b85ccd64b3ae524dd19d7ce070c696` (`SUI_CONFIG_DIR=~/.sui-testnet`, active env
`testnet`, chain id `4c78adac`). Recorded in `Move/Published.toml`.

Terms used: goal 0.1 SUI, per-wallet cap 0.2 SUI, closing time `now + 60 s`; one contribution of 0.1 SUI (total =
goal → SUCCEEDED).

| step | digest |
|---|---|
| publish | `GzFRSxNGmDgWJVeZWpj14RuWoCpoFSCVqyZ9RybR1vHq` |
| `create(100000000, 200000000, now + 60000, 0x6)` — Presale `0x75459fffe14565efe2c119b86d4aa14133c870661edad0ee8be56811e690477a` (shared, initial version 1144453393) | `HTdmKxW4vJgKWJnYEbWhReq75dyH3pUQBjB53H7Lf5BF` |
| `contribute(presale, 0.1 SUI, 0x6)` | `6qyDJmS4UkZEf4NsDY5tweBvmGFwSuhgTjQpcw5F3hno` |
| `finalize(presale, 0x6)` after the close → SUCCEEDED | `7oLkQ4prmQ6MnbtEpuURXtBGtny36D2YPyQwkQaWykTi` |
| `claim(presale)` by the creator | `7JTWyiZjRzv4Pmx4mHUBstcHmWNPdoUM875QCRy4mW6H` |

All five transactions: `status: success`. Balance after the run: 1.61 SUI.

```
PL=0x608398e64d8f9f498b5d18b4920ff5be333272d5c00219e2a600be6ca0174f6b
sui client ptb --move-call $PL::presale::create 100000000 200000000 $CLOSES_MS @0x6 --gas-budget 300000000
sui client ptb --split-coins gas [100000000] --assign e \
  --move-call $PL::presale::contribute @$PRESALE e.0 @0x6 --gas-budget 200000000
sui client ptb --move-call $PL::presale::finalize @$PRESALE @0x6 --gas-budget 200000000
sui client ptb --move-call $PL::presale::claim @$PRESALE --gas-budget 200000000
```

## Sui mainnet

Not deployed: needs a funded mainnet wallet (`SUI_CONFIG_DIR=~/.sui-mainnet`, active env `mainnet`) and the same
commands with `sui client publish --gas-budget 2000000000 --json Move`. The `UpgradeCap` of the publication is the
upgrade authority.
