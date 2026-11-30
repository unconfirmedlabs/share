// Copyright (c) Unconfirmed Labs, Inc.
// SPDX-License-Identifier: Apache-2.0

module share::share;

// === Errors ===

const ENotEnough: u64 = 0;
const EIssuanceMismatch: u64 = 1;
const ENonZero: u64 = 2;

// === Structs ===

public struct Share has store {
    issuance_id: ID,
    value: u64,
}

// === Public Functions ===

public fun zero(issuance_id: ID): Share {
    Share { issuance_id, value: 0 }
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

public fun issuance_id(self: &Share): ID {
    self.issuance_id
}

public fun value(self: &Share): u64 {
    self.value
}

// === Package Functions ===

public(package) fun new(issuance_id: ID, value: u64): Share {
    Share { issuance_id, value }
}
