// Copyright (c) Unconfirmed Labs, Inc.
// SPDX-License-Identifier: Apache-2.0

#[test_only]
module share::share_tests;

use share::{issuance::{Self, Issuance, IssuanceCreatedEvent}, share::{Self, Share}};
use std::{u64, unit_test::{assert_eq, destroy}};
use sui::{derived_object, event, test_scenario as ts};

const SUPPLY: u64 = 100_000_000_000_000;
const DECIMALS: u8 = 6;
const ALICE: address = @0xA;
const BOB: address = @0xB;

public struct Parent has key {
    id: UID,
}

public struct Wallet has key, store {
    id: UID,
    shares: Share,
}

// === Helpers ===

fun new_parent(ctx: &mut TxContext): Parent {
    Parent { id: object::new(ctx) }
}

fun configurable_split_join(supply: u64, decimals: u8, ctx: &mut TxContext) {
    let mut parent = new_parent(ctx);
    let (issuance, mut shares) = issuance::new(&mut parent.id, supply, decimals);
    assert_eq!(issuance.supply(), supply);
    assert_eq!(issuance.decimals(), decimals);
    assert_eq!(shares.value(), supply);
    let unit = shares.split(1);
    assert_eq!(shares.join(unit), supply);
    let all = shares.split(supply);
    shares.destroy_zero();
    assert_eq!(all.value(), issuance.supply());
    destroy(all);
    destroy(issuance);
    destroy(parent);
}

// === Lifecycle ===

#[test]
fun production_lifecycle_and_frozen_issuance() {
    let mut scenario = ts::begin(ALICE);
    let mut parent = new_parent(scenario.ctx());
    let parent_id = object::id(&parent);
    let expected = issuance::derive_address(parent_id);
    let (issuance, shares) = issuance::new(&mut parent.id, SUPPLY, DECIMALS);
    let issuance_id = object::id(&issuance);
    assert_eq!(object::id_address(&issuance), expected);
    assert_eq!(shares.issuance_id(), issuance_id);
    let events = event::events_by_type<IssuanceCreatedEvent>();
    assert_eq!(events.length(), 1);
    let (
        ev_issuance_id,
        ev_parent_id,
        ev_supply,
        ev_decimals,
    ) = issuance::issuance_created_fields_for_testing(&events[0]);
    assert_eq!(ev_issuance_id, issuance_id);
    assert_eq!(ev_parent_id, parent_id);
    assert_eq!(ev_supply, SUPPLY);
    assert_eq!(ev_decimals, DECIMALS);
    issuance.freeze();
    transfer::public_transfer(Wallet { id: object::new(scenario.ctx()), shares }, ALICE);
    transfer::share_object(parent);
    scenario.next_tx(ALICE);
    let frozen = scenario.take_immutable_by_id<Issuance>(issuance_id);
    assert_eq!(object::id_address(&frozen), expected);
    assert_eq!(frozen.parent_id(), parent_id);
    assert_eq!(frozen.supply(), SUPPLY);
    assert_eq!(frozen.decimals(), DECIMALS);
    let Wallet { id, mut shares } = scenario.take_from_sender<Wallet>();
    id.delete();
    assert_eq!(shares.value(), SUPPLY);
    let gift = shares.split(500);
    transfer::public_transfer(Wallet { id: object::new(scenario.ctx()), shares: gift }, BOB);
    transfer::public_transfer(Wallet { id: object::new(scenario.ctx()), shares }, ALICE);
    ts::return_immutable(frozen);
    scenario.next_tx(BOB);
    let wallet = scenario.take_from_sender<Wallet>();
    assert_eq!(wallet.shares.issuance_id(), issuance_id);
    assert_eq!(wallet.shares.value(), 500);
    scenario.return_to_sender(wallet);
    scenario.end();
}

#[test]
fun split_join_and_zero_conserve_supply() {
    let ctx = &mut tx_context::dummy();
    let mut parent = new_parent(ctx);
    let (issuance, mut shares) = issuance::new(&mut parent.id, SUPPLY, DECIMALS);
    let issuance_id = object::id(&issuance);
    let mut artist = shares.split(15_000);
    let fans = artist.split(5_000);
    assert_eq!(artist.value(), 10_000);
    assert_eq!(fans.issuance_id(), issuance_id);
    assert_eq!(shares.join(artist), SUPPLY - 5_000);
    assert_eq!(shares.join(fans), SUPPLY);
    assert_eq!(shares.join(issuance.zero()), SUPPLY);
    assert_eq!(shares.join(share::zero(issuance_id)), SUPPLY);
    shares.split(0).destroy_zero();
    let all = shares.split(SUPPLY);
    shares.destroy_zero();
    assert_eq!(all.value(), SUPPLY);
    destroy(all);
    destroy(issuance);
    destroy(parent);
}

#[test]
fun parents_have_independent_issuances() {
    let ctx = &mut tx_context::dummy();
    let mut a = new_parent(ctx);
    let mut b = new_parent(ctx);
    let (ia, sa) = issuance::new(&mut a.id, SUPPLY, DECIMALS);
    let (ib, sb) = issuance::new(&mut b.id, SUPPLY, DECIMALS);
    assert!(sa.issuance_id() != sb.issuance_id());
    assert_eq!(ia.parent_id(), object::id(&a));
    assert_eq!(ib.parent_id(), object::id(&b));
    assert_eq!(sa.value(), sb.value());
    destroy(ia);
    destroy(sa);
    destroy(ib);
    destroy(sb);
    destroy(a);
    destroy(b);
}

#[test]
fun configurable_supply_and_decimal_boundaries() {
    let ctx = &mut tx_context::dummy();
    configurable_split_join(1, 0, ctx);
    configurable_split_join(57, 8, ctx);
    configurable_split_join(SUPPLY, DECIMALS, ctx);
    configurable_split_join(u64::max_value!(), 255, ctx);
}

// === Aborts ===

#[test, expected_failure(abort_code = derived_object::EObjectAlreadyExists)]
fun duplicate_issuance_aborts() {
    let ctx = &mut tx_context::dummy();
    let mut parent = new_parent(ctx);
    let (first, first_shares) = issuance::new(&mut parent.id, SUPPLY, DECIMALS);
    destroy(first);
    destroy(first_shares);
    let (second, second_shares) = issuance::new(&mut parent.id, SUPPLY, DECIMALS);
    destroy(second);
    destroy(second_shares);
    destroy(parent);
}

#[test, expected_failure(abort_code = issuance::EZeroSupply)]
fun zero_supply_aborts() {
    let ctx = &mut tx_context::dummy();
    let mut parent = new_parent(ctx);
    let (issuance, shares) = issuance::new(&mut parent.id, 0, DECIMALS);
    destroy(issuance);
    destroy(shares);
    destroy(parent);
}

#[test, expected_failure(abort_code = share::ENotEnough)]
fun oversplit_aborts() {
    let ctx = &mut tx_context::dummy();
    let mut parent = new_parent(ctx);
    let (issuance, mut shares) = issuance::new(&mut parent.id, SUPPLY, DECIMALS);
    let invalid = shares.split(SUPPLY + 1);
    destroy(invalid);
    destroy(shares);
    destroy(issuance);
    destroy(parent);
}

#[test, expected_failure(abort_code = share::ENonZero)]
fun destroy_nonzero_aborts() {
    let ctx = &mut tx_context::dummy();
    let mut parent = new_parent(ctx);
    let (issuance, shares) = issuance::new(&mut parent.id, SUPPLY, DECIMALS);
    shares.destroy_zero();
    destroy(issuance);
    destroy(parent);
}

#[test, expected_failure(abort_code = share::EIssuanceMismatch)]
fun cross_issuance_join_aborts() {
    let ctx = &mut tx_context::dummy();
    let mut a = new_parent(ctx);
    let mut b = new_parent(ctx);
    let (ia, mut sa) = issuance::new(&mut a.id, SUPPLY, DECIMALS);
    let (ib, sb) = issuance::new(&mut b.id, SUPPLY, DECIMALS);
    sa.join(sb);
    destroy(ia);
    destroy(ib);
    destroy(sa);
    destroy(a);
    destroy(b);
}

#[test, expected_failure(abort_code = share::EIssuanceMismatch)]
fun cross_issuance_zero_join_aborts() {
    let ctx = &mut tx_context::dummy();
    let mut a = new_parent(ctx);
    let mut b = new_parent(ctx);
    let (ia, mut sa) = issuance::new(&mut a.id, SUPPLY, DECIMALS);
    let (ib, sb) = issuance::new(&mut b.id, SUPPLY, DECIMALS);
    sa.join(ib.zero());
    destroy(ia);
    destroy(ib);
    destroy(sa);
    destroy(sb);
    destroy(a);
    destroy(b);
}
