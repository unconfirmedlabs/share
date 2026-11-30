// Copyright (c) Unconfirmed Labs, Inc.
// SPDX-License-Identifier: Apache-2.0

module share::issuance;

use share::share::{Self, Share};
use sui::{derived_object::{Self, claim}, event::emit};

// === Errors ===

const EZeroSupply: u64 = 0;

// === Structs ===

public struct Issuance has key {
    id: UID,
    parent_id: ID,
    supply: u64,
    decimals: u8,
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
    (issuance, share::new(issuance_id, supply))
}

public fun freeze_issuance(self: Issuance) {
    transfer::freeze_object(self);
}

public fun zero(self: &Issuance): Share {
    share::zero(object::id(self))
}

// === View Functions ===

public fun derive_address(parent_id: ID): address {
    derived_object::derive_address(parent_id, IssuanceKey())
}

public fun parent_id(self: &Issuance): ID {
    self.parent_id
}

public fun supply(self: &Issuance): u64 {
    self.supply
}

public fun decimals(self: &Issuance): u8 {
    self.decimals
}

// === Test Functions ===

#[test_only]
public fun issuance_created_fields_for_testing(event: &IssuanceCreatedEvent): (ID, ID, u64, u8) {
    (event.issuance_id, event.parent_id, event.supply, event.decimals)
}
