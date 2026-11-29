// Copyright (c) Unconfirmed Labs, Inc.
// SPDX-License-Identifier: Apache-2.0

module share::share;

use sui::{derived_object::{Self, claim}, event::emit};

// === Errors ===

const ENotEnough: u64 = 0;
const EIssuanceMismatch: u64 = 1;
const ENonZero: u64 = 2;
const EZeroSupply: u64 = 3;

// === Structs ===

public struct Issuance has key {
    id: UID,
    parent_id: ID,
    supply: u64,
    decimals: u8,
}

public struct Share has store {
    issuance_id: ID,
    value: u64,
}

public struct IssuanceKey() has copy, drop, store;

// === Events ===

public struct IssuanceCreatedEvent has copy, drop {
    issuance_id: ID,
    parent_id: ID,
    supply: u64,
    decimals: u8,
}

// === Method Aliases ===

public use fun freeze_issuance as Issuance.freeze;
public use fun issuance_parent_id as Issuance.parent_id;
public use fun issuance_supply as Issuance.supply;
public use fun issuance_decimals as Issuance.decimals;

// === Public Functions ===

public fun new(parent: &mut UID, supply: u64, decimals: u8): (Issuance, Share) {
    assert!(supply > 0, EZeroSupply);
    let issuance = Issuance {
        id: claim(parent, IssuanceKey()),
        parent_id: parent.to_inner(),
        supply,
        decimals,
    };
    let issuance_id = object::id(&issuance);
    emit(IssuanceCreatedEvent {
        issuance_id,
        parent_id: issuance.parent_id,
        supply,
        decimals,
    });
    (issuance, Share { issuance_id, value: supply })
}

public fun freeze_issuance(issuance: Issuance) {
    transfer::freeze_object(issuance);
}

public fun zero(issuance: &Issuance): Share {
    Share { issuance_id: object::id(issuance), value: 0 }
}

public fun join(self: &mut Share, share: Share): u64 {
    let Share { issuance_id, value } = share;
    assert!(self.issuance_id == issuance_id, EIssuanceMismatch);
    self.value = self.value + value;
    self.value
}

public fun split(self: &mut Share, amount: u64): Share {
    assert!(self.value >= amount, ENotEnough);
    self.value = self.value - amount;
    Share { issuance_id: self.issuance_id, value: amount }
}

public fun destroy_zero(self: Share) {
    let Share { issuance_id: _, value } = self;
    assert!(value == 0, ENonZero);
}

// === View Functions ===

public fun derive_address(parent_id: ID): address {
    derived_object::derive_address(parent_id, IssuanceKey())
}

public fun issuance_parent_id(issuance: &Issuance): ID {
    issuance.parent_id
}

public fun issuance_supply(issuance: &Issuance): u64 {
    issuance.supply
}

public fun issuance_decimals(issuance: &Issuance): u8 {
    issuance.decimals
}

public fun issuance_id(self: &Share): ID {
    self.issuance_id
}

public fun value(self: &Share): u64 {
    self.value
}

// === Test Functions ===

#[test_only]
public fun issuance_created_fields_for_testing(event: &IssuanceCreatedEvent): (ID, ID, u64, u8) {
    (event.issuance_id, event.parent_id, event.supply, event.decimals)
}
