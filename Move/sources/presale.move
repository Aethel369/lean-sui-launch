/// A presale with fixed terms: a goal, a per-wallet cap and a closing time. Contributions are SUI held in
/// `Balance<SUI>` inside the shared `Presale`; after the closing time `finalize` decides the outcome from
/// `total >= goal`, the creator claims the raise on success, each contributor refunds their own contribution on
/// failure.
module launch::presale;

use sui::balance::{Self, Balance};
use sui::clock::Clock;
use sui::coin::{Self, Coin};
use sui::event;
use sui::sui::SUI;
use sui::vec_map::{Self, VecMap};

const OPEN: u8 = 0;
const SUCCEEDED: u8 = 1;
const FAILED: u8 = 2;
const CLOSED: u8 = 3;

const EClosed: u64 = 1;
const ENotEnded: u64 = 2;
const ENotCreator: u64 = 3;
const ECapExceeded: u64 = 4;
const EZeroAmount: u64 = 5;
const EBadTerms: u64 = 6;
const EWrongState: u64 = 7;
const ENothingToRefund: u64 = 8;
const EAlreadyFinalized: u64 = 9;
const ENotOpen: u64 = 10;
const EOverflow: u64 = 11;

public struct Presale has key {
    id: UID,
    creator: address,
    goal: u64,
    cap_per_wallet: u64,
    closes_ms: u64,
    raised: Balance<SUI>,
    total: u64,
    contributions: VecMap<address, u64>,
    state: u8,
}

public struct PresaleCreated has copy, drop {
    presale_id: ID,
    creator: address,
    goal: u64,
    cap_per_wallet: u64,
    closes_ms: u64,
}

public struct Contributed has copy, drop {
    presale_id: ID,
    contributor: address,
    amount: u64,
    total: u64,
}

public struct Finalized has copy, drop {
    presale_id: ID,
    succeeded: bool,
    total: u64,
}

public struct Claimed has copy, drop {
    presale_id: ID,
    creator: address,
    amount: u64,
}

public struct Refunded has copy, drop {
    presale_id: ID,
    contributor: address,
    amount: u64,
}

// ------------------------------------------------------------------ instructions

public fun create(goal: u64, cap_per_wallet: u64, closes_ms: u64, clock: &Clock, ctx: &mut TxContext) {
    assert!(goal > 0 && cap_per_wallet > 0, EBadTerms);
    assert!(closes_ms > clock.timestamp_ms(), EBadTerms);
    let creator = ctx.sender();
    let presale = Presale {
        id: object::new(ctx),
        creator,
        goal,
        cap_per_wallet,
        closes_ms,
        raised: balance::zero(),
        total: 0,
        contributions: vec_map::empty(),
        state: OPEN,
    };
    event::emit(PresaleCreated {
        presale_id: object::id(&presale),
        creator,
        goal,
        cap_per_wallet,
        closes_ms,
    });
    transfer::share_object(presale);
}

public fun contribute(presale: &mut Presale, coin: Coin<SUI>, clock: &Clock, ctx: &TxContext) {
    assert!(presale.state == OPEN, ENotOpen);
    assert!(clock.timestamp_ms() <= presale.closes_ms, EClosed);
    let amount = coin.value();
    assert!(amount > 0, EZeroAmount);
    let who = ctx.sender();
    let prev = if (presale.contributions.contains(&who)) {
        *presale.contributions.get(&who)
    } else {
        0
    };
    let new_amount = (prev as u128) + (amount as u128);
    assert!(new_amount <= (presale.cap_per_wallet as u128), ECapExceeded);
    let total = (presale.total as u128) + (amount as u128);
    assert!(total <= 18446744073709551615, EOverflow);
    presale.total = (total as u64);
    if (presale.contributions.contains(&who)) {
        *presale.contributions.get_mut(&who) = (new_amount as u64);
    } else {
        presale.contributions.insert(who, (new_amount as u64));
    };
    presale.raised.join(coin.into_balance());
    event::emit(Contributed {
        presale_id: object::id(presale),
        contributor: who,
        amount,
        total: presale.total,
    });
}

public fun finalize(presale: &mut Presale, clock: &Clock) {
    assert!(presale.state == OPEN, EAlreadyFinalized);
    assert!(clock.timestamp_ms() > presale.closes_ms, ENotEnded);
    presale.state = if (presale.total >= presale.goal) { SUCCEEDED } else { FAILED };
    event::emit(Finalized {
        presale_id: object::id(presale),
        succeeded: presale.state == SUCCEEDED,
        total: presale.total,
    });
}

public fun claim(presale: &mut Presale, ctx: &mut TxContext) {
    assert!(ctx.sender() == presale.creator, ENotCreator);
    assert!(presale.state == SUCCEEDED, EWrongState);
    let amount = presale.raised.value();
    presale.state = CLOSED;
    let coin = coin::take(&mut presale.raised, amount, ctx);
    transfer::public_transfer(coin, presale.creator);
    event::emit(Claimed { presale_id: object::id(presale), creator: presale.creator, amount });
}

/// Returns the contributor's coin; the caller transfers it (a transfer to the sender inside would make the call
/// non-composable in a PTB).
public fun refund(presale: &mut Presale, ctx: &mut TxContext): Coin<SUI> {
    assert!(presale.state == FAILED, EWrongState);
    let who = ctx.sender();
    assert!(presale.contributions.contains(&who), ENothingToRefund);
    let (_, amount) = presale.contributions.remove(&who);
    assert!(amount > 0, ENothingToRefund);
    let coin = coin::take(&mut presale.raised, amount, ctx);
    event::emit(Refunded { presale_id: object::id(presale), contributor: who, amount });
    coin
}

// ------------------------------------------------------------------ views

public fun creator(presale: &Presale): address { presale.creator }
public fun goal(presale: &Presale): u64 { presale.goal }
public fun cap_per_wallet(presale: &Presale): u64 { presale.cap_per_wallet }
public fun closes_ms(presale: &Presale): u64 { presale.closes_ms }
public fun total(presale: &Presale): u64 { presale.total }
public fun raised(presale: &Presale): u64 { presale.raised.value() }
public fun state(presale: &Presale): u8 { presale.state }
public fun contribution(presale: &Presale, who: address): u64 {
    if (presale.contributions.contains(&who)) { *presale.contributions.get(&who) } else { 0 }
}
