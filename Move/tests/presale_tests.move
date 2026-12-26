#[test_only]
module launch::presale_tests;

use launch::presale::{Self, Presale};
use std::unit_test::assert_eq;
use sui::clock;
use sui::coin::{Self, Coin};
use sui::sui::SUI;
use sui::test_scenario;

const CREATOR: address = @0xA;
const ALICE: address = @0xB;
const BOB: address = @0xC;

const GOAL: u64 = 1000;
const CAP: u64 = 600;
const CLOSES: u64 = 5_000;

fun sui(s: &mut test_scenario::Scenario, value: u64): Coin<SUI> { coin::mint_for_testing<SUI>(value, s.ctx()) }

/// A presale with the terms above, created in the current transaction.
fun new_presale(s: &mut test_scenario::Scenario) {
    presale::create(GOAL, CAP, CLOSES, clock::borrow(), s.ctx());
}

/// Alice contributes 400 then 200 (cap 600 reached), Bob 500: total 1100 >= goal. After closing, the creator
/// claims 1100.
#[test]
fun a_successful_presale_pays_the_creator() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);

    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 400), clock::borrow(), s.ctx());
        assert_eq!(presale::total(&p), 400);
        assert_eq!(presale::contribution(&p, ALICE), 400);
        test_scenario::return_shared(p);
    };
    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 200), clock::borrow(), s.ctx());
        assert_eq!(presale::contribution(&p, ALICE), 600);
        assert_eq!(presale::raised(&p), 600);
        test_scenario::return_shared(p);
    };
    s.next_tx(BOB);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 500), clock::borrow(), s.ctx());
        assert_eq!(presale::total(&p), 1100);
        assert_eq!(presale::contribution(&p, BOB), 500);
        test_scenario::return_shared(p);
    };

    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    {
        let mut p = s.take_shared<Presale>();
        presale::finalize(&mut p, clock::borrow());
        assert_eq!(presale::state(&p), 1);
        test_scenario::return_shared(p);
    };

    s.next_tx(CREATOR);
    {
        let mut p = s.take_shared<Presale>();
        presale::claim(&mut p, s.ctx());
        assert_eq!(presale::state(&p), 3);
        assert_eq!(presale::raised(&p), 0);
        test_scenario::return_shared(p);
    };
    s.next_tx(CREATOR);
    let paid = s.take_from_address<Coin<SUI>>(CREATOR);
    assert_eq!(paid.value(), 1100);
    coin::burn_for_testing(paid);
    s.end();
}

/// A presale that misses its goal: after closing, each contributor takes back exactly what they put in.
#[test]
fun a_failed_presale_refunds_each_contributor() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 100), clock::borrow(), s.ctx());
        test_scenario::return_shared(p);
    };
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    {
        let mut p = s.take_shared<Presale>();
        presale::finalize(&mut p, clock::borrow());
        assert_eq!(presale::state(&p), 2);
        test_scenario::return_shared(p);
    };
    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        let back = presale::refund(&mut p, s.ctx());
        assert_eq!(back.value(), 100);
        assert_eq!(presale::raised(&p), 0);
        assert_eq!(presale::contribution(&p, ALICE), 0);
        transfer::public_transfer(back, ALICE);
        test_scenario::return_shared(p);
    };
    s.next_tx(ALICE);
    let back = s.take_from_address<Coin<SUI>>(ALICE);
    assert_eq!(back.value(), 100);
    coin::burn_for_testing(back);
    s.end();
}

#[test, expected_failure(abort_code = 4, location = launch::presale)]
fun exceeding_the_wallet_cap_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    s.next_tx(ALICE);
    let mut p = s.take_shared<Presale>();
    presale::contribute(&mut p, sui(&mut s, 400), clock::borrow(), s.ctx());
    presale::contribute(&mut p, sui(&mut s, 201), clock::borrow(), s.ctx());
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 1, location = launch::presale)]
fun contributing_after_the_close_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    let mut p = s.take_shared<Presale>();
    presale::contribute(&mut p, sui(&mut s, 100), clock::borrow(), s.ctx());
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 2, location = launch::presale)]
fun finalizing_before_the_close_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    s.next_tx(CREATOR);
    let mut p = s.take_shared<Presale>();
    presale::finalize(&mut p, clock::borrow());
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 3, location = launch::presale)]
fun claiming_by_a_stranger_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    presale::create(GOAL, 1000, CLOSES, clock::borrow(), s.ctx());
    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 1000), clock::borrow(), s.ctx());
        test_scenario::return_shared(p);
    };
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    {
        let mut p = s.take_shared<Presale>();
        presale::finalize(&mut p, clock::borrow());
        test_scenario::return_shared(p);
    };
    s.next_tx(ALICE);
    let mut p = s.take_shared<Presale>();
    presale::claim(&mut p, s.ctx());
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 7, location = launch::presale)]
fun claiming_a_failed_presale_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    {
        let mut p = s.take_shared<Presale>();
        presale::finalize(&mut p, clock::borrow());
        test_scenario::return_shared(p);
    };
    s.next_tx(CREATOR);
    let mut p = s.take_shared<Presale>();
    presale::claim(&mut p, s.ctx());
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 9, location = launch::presale)]
fun finalizing_twice_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    let mut p = s.take_shared<Presale>();
    presale::finalize(&mut p, clock::borrow());
    presale::finalize(&mut p, clock::borrow());
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 8, location = launch::presale)]
fun a_second_refund_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 100), clock::borrow(), s.ctx());
        test_scenario::return_shared(p);
    };
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    {
        let mut p = s.take_shared<Presale>();
        presale::finalize(&mut p, clock::borrow());
        test_scenario::return_shared(p);
    };
    s.next_tx(ALICE);
    let mut p = s.take_shared<Presale>();
    let back = presale::refund(&mut p, s.ctx());
    coin::burn_for_testing(back);
    let again = presale::refund(&mut p, s.ctx());
    coin::burn_for_testing(again);
    test_scenario::return_shared(p);
    abort
}

#[test, expected_failure(abort_code = 6, location = launch::presale)]
fun bad_terms_are_refused() {
    let mut s = test_scenario::begin(CREATOR);
    presale::create(0, CAP, CLOSES, clock::borrow(), s.ctx());
    s.end();
}

#[test, expected_failure(abort_code = 8, location = launch::presale)]
fun refunding_without_a_contribution_aborts() {
    let mut s = test_scenario::begin(CREATOR);
    new_presale(&mut s);
    s.next_tx(ALICE);
    {
        let mut p = s.take_shared<Presale>();
        presale::contribute(&mut p, sui(&mut s, 100), clock::borrow(), s.ctx());
        test_scenario::return_shared(p);
    };
    let builder = s.ctx_builder().set_clock_timestamp(CLOSES + 1);
    s.next_with_context(builder);
    {
        let mut p = s.take_shared<Presale>();
        presale::finalize(&mut p, clock::borrow());
        test_scenario::return_shared(p);
    };
    s.next_tx(BOB);
    let mut p = s.take_shared<Presale>();
    let back = presale::refund(&mut p, s.ctx());
    coin::burn_for_testing(back);
    test_scenario::return_shared(p);
    abort
}
