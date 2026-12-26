# lean-sui-launch

A presale with fixed terms on Sui (`launch::presale`), its Move unit tests, and a Lean model of its accounting.

```
Move/sources/presale.move   launch::presale: Presale (shared), create / contribute / finalize / claim / refund
Move/tests/presale_tests.move   11 Move unit tests
Program.lean                Presale model (per-wallet contribution + total) and its theorems
Proof/Axioms.lean           #print axioms
```

## The presale

`create(goal, cap_per_wallet, closes_ms, clock, ctx)` fixes the terms (goal > 0, cap > 0, closing time in the future)
and shares the `Presale`; contributions are SUI in a `Balance<SUI>` inside it.

* `contribute(presale, coin, clock, ctx)` — only while open and up to the closing time; a wallet's contributions
  after this one must be ≤ `cap_per_wallet`; `total`, `raised` and the `VecMap` entry move together.
* `finalize(presale, clock)` — once, after the closing time: `SUCCEEDED` if `total >= goal`, else `FAILED`.
* `claim(presale, ctx)` — the creator, on `SUCCEEDED`: takes the whole raise and closes the presale.
* `refund(presale, ctx): Coin<SUI>` — a contributor, on `FAILED`: returns exactly that wallet's contribution and
  removes the entry; returns the coin instead of transferring it inside, so the call composes in a PTB.

## Tests

```
export SUI_CONFIG_DIR=<a dir with an empty sui.keystore and a client.yaml>
sui move test --path Move
```

11 of 11 pass: a successful presale (Alice 400 + 200 = cap 600, Bob 500, total 1100 ≥ goal 1000) lets the creator
claim 1100; a failed presale (100 raised) refunds each contributor exactly 100; refusals: cap exceeded (4),
contribute after close (1), finalize before close (2), claim by a stranger (3), claim on a failed presale (7),
finalize twice (9), second refund (8), bad terms (6), refund without a contribution (8).

## Lean

```
lake update && lake build
lake env lean Proof/Axioms.lean
```

`Program.Presale` keeps `contrib : Address → Nat` and `total`. Theorems: `contribute_ok` (a success takes exactly the
amount to that wallet and the total, respects the cap, touches no other wallet), `refund_ok` (returns the wallet's
whole contribution, zeroes it, takes that amount from the total; needs `contrib who ≤ total`, which the Move state
guarantees since `raised = total`), `contribute_then_refund` (the total goes back to `total - contrib who` and the
wallet to zero) and `contribute_refund_of_fresh_wallet` (a wallet with no prior contribution leaves the accounting
untouched).

## License

MIT.
