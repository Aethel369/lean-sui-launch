import Kit

/-!
# The presale's accounting, in Lean

`Move/sources/presale.move` is `launch::presale`. This file models what the module keeps of a presale — each
address's contribution and the total raised — and proves what the Move code's guards are there to give: a
contribution never takes a wallet past the cap, it adds exactly its amount to that wallet and to the total, a
refund returns exactly the wallet's contribution and only that, and contributing then refunding leaves the
accounting where it was.
-/

open Kit

namespace Program

/-- The accounting of a presale: the contribution of every address and the total raised. -/
structure Presale where
  contrib : Address → Nat
  total : Nat

/-- `contribute`: accepted exactly when it keeps the wallet at or below `cap`. -/
def Presale.contribute (p : Presale) (cap : Nat) (who : Address) (amount : Nat) : Option Presale :=
  if p.contrib who + amount ≤ cap then
    some { contrib := fun a => if a = who then p.contrib a + amount else p.contrib a,
           total := p.total + amount }
  else
    none

/-- `refund`: gives back the wallet's whole contribution when it is positive, and zeroes the entry. -/
def Presale.refund (p : Presale) (who : Address) : Option (Presale × Nat) :=
  if p.contrib who = 0 then
    none
  else
    some ({ contrib := fun a => if a = who then 0 else p.contrib a,
            total := p.total - p.contrib who }, p.contrib who)

/-- A successful `contribute` respects the cap, credits the wallet and the total by the amount, and touches no other
wallet. -/
theorem contribute_ok {p q : Presale} {cap : Nat} {who : Address} {amount : Nat}
    (h : p.contribute cap who amount = some q) :
    q.contrib who = p.contrib who + amount ∧ q.contrib who ≤ cap ∧
      (∀ a, a ≠ who → q.contrib a = p.contrib a) ∧ q.total = p.total + amount := by
  unfold Presale.contribute at h
  split at h
  · rename_i hle
    injection h with h; subst h
    refine ⟨by simp, by simpa using hle, fun a ha => by simp [ha], rfl⟩
  · cases h

/-- A successful `refund` returns exactly the wallet's contribution, zeroes it, touches no other wallet, and takes the
same amount from the total. -/
theorem refund_ok {p q : Presale} {who : Address} {amount : Nat}
    (hle : p.contrib who ≤ p.total) (h : p.refund who = some (q, amount)) :
    amount = p.contrib who ∧ 0 < amount ∧ q.contrib who = 0 ∧
      (∀ a, a ≠ who → q.contrib a = p.contrib a) ∧ q.total + amount = p.total := by
  unfold Presale.refund at h
  split at h
  · cases h
  · rename_i hne
    injection h with hp
    injection hp with hq hamt
    cases hq
    cases hamt
    have hpos : 0 < p.contrib who := Nat.pos_of_ne_zero hne
    refine ⟨rfl, hpos, by simp, fun a ha => by simp [ha], ?_⟩
    dsimp only
    omega

/-- Contributing and then refunding: the refund returns what the wallet had plus what it just contributed, the
wallet is left at zero and the total goes back to `p.total - p.contrib who`. In particular, a wallet that had
contributed nothing leaves the accounting exactly as it was. -/
theorem contribute_then_refund {p q r : Presale} {cap : Nat} {who : Address} {amount refunded : Nat}
    (hle : p.contrib who ≤ p.total) (hc : p.contribute cap who amount = some q)
    (hr : q.refund who = some (r, refunded)) :
    refunded = p.contrib who + amount ∧ r.contrib who = 0 ∧ r.total = p.total - p.contrib who ∧
      (∀ a, a ≠ who → r.contrib a = p.contrib a) := by
  obtain ⟨h1, _, hqother, htot1⟩ := contribute_ok hc
  obtain ⟨hamt, _, hzero, hother, htot2⟩ := refund_ok (by omega) hr
  rw [h1] at hamt
  refine ⟨hamt, hzero, ?_, fun a ha => by rw [hother a ha, hqother a ha]⟩
  · rw [hamt, htot1] at htot2
    rw [← Nat.add_assoc] at htot2
    have hcancel : r.total + p.contrib who = p.total := Nat.add_right_cancel htot2
    omega

/-- A wallet with no prior contribution that contributes and refunds leaves the accounting untouched. -/
theorem contribute_refund_of_fresh_wallet {p q r : Presale} {cap : Nat} {who : Address} {amount refunded : Nat}
    (hfresh : p.contrib who = 0) (hc : p.contribute cap who amount = some q)
    (hr : q.refund who = some (r, refunded)) :
    r.contrib = p.contrib ∧ r.total = p.total := by
  obtain ⟨hamt, hzero, htot, hother⟩ := contribute_then_refund (by omega) hc hr
  refine ⟨?_, by rw [htot, hfresh]; exact Nat.sub_zero _⟩
  funext a
  by_cases ha : a = who
  · subst ha; rw [hzero, hfresh]
  · exact hother a ha

end Program
