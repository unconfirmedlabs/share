# share

Native, fixed-supply, ID-bound shares scoped to a parent Sui object. One `Issuance` is derived permanently per parent under `IssuanceKey()`, and `Share` values hold linear units of that issuance without requiring a per-asset coin type or package publish. The package is parent-agnostic and has no dependencies beyond the Sui framework.

## What it stores

- **`Issuance`** (`key`): derived from `parent: &mut UID` under `IssuanceKey()`. Stores `parent_id: ID`, `supply: u64`, and `decimals: u8`. Permanent: no deletion path and no `uid_mut` are exposed, so a parent has at most one issuance ever. Frozen via `freeze_issuance` (`issuance.freeze()`).
- **`Share`** (`store`): stores `issuance_id: ID` and `value: u64`. Has no `key`, `copy`, or `drop`; holders store shares inside an application container (for example a stake object).
- **`IssuanceKey()`** (`copy, drop, store`): package-private derivation key claiming the parent's single issuance slot.

## API

### Public functions

| Function | Description | Aborts |
|---|---|---|
| `new(parent, supply, decimals)` | Claims `IssuanceKey()` on `parent`, emits `IssuanceCreatedEvent`, and returns `(Issuance, Share)` with the full `supply`. | `EZeroSupply`, `derived_object::EObjectAlreadyExists` |
| `freeze_issuance(issuance)` | Freezes `Issuance` (`issuance.freeze()`). | — |
| `zero(issuance)` | Returns a zero-value `Share` bound to `issuance`. | — |
| `join(self, share)` | Merges `share` into `self` and returns the new total. | `EIssuanceMismatch` |
| `split(self, amount)` | Splits `amount` units off `self` into a new `Share`. | `ENotEnough` |
| `destroy_zero(self)` | Consumes a zero-value `Share`. | `ENonZero` |

### Views

| Function | Returns |
|---|---|
| `derive_address(parent_id)` | Deterministic `address` of the parent's `Issuance` (`derived_object::derive_address`). |
| `issuance_parent_id(issuance)` (`issuance.parent_id()`) | `ID` of the parent object. |
| `issuance_supply(issuance)` (`issuance.supply()`) | Total fixed supply in base units (`u64`). |
| `issuance_decimals(issuance)` (`issuance.decimals()`) | Display precision (`u8`). |
| `issuance_id(self)` | `ID` of the share's `Issuance`. |
| `value(self)` | Unit balance held by `self` (`u64`). |

## Events

| Event | When | Payload |
|---|---|---|
| `IssuanceCreatedEvent` | `new` claims a parent's issuance | `issuance_id: ID`, `parent_id: ID`, `supply: u64`, `decimals: u8` |

## Errors

| Code | Constant | Condition |
|---|---|---|
| 0 | `ENotEnough` | `split` requested more than `self.value`. |
| 1 | `EIssuanceMismatch` | `join` received a `Share` from another `Issuance` (including zero values). |
| 2 | `ENonZero` | `destroy_zero` received a non-zero `Share`. |
| 3 | `EZeroSupply` | `new` called with `supply == 0`. |
| — | `sui::derived_object::EObjectAlreadyExists` | `new` called on a parent that already claimed an issuance. |

## Dependencies

None beyond the implicit `std` and `sui` framework packages.

## Integrator notes

- **One issuance per parent, ever.** `new` claims `IssuanceKey()` on the parent's `UID` via `derived_object::claim`. Because `Issuance` exposes neither deletion nor `uid_mut`, the slot can never be released or re-claimed.
- **Fixed supply and conservation.** `Share` values come only from `new` (the entire supply), `zero` (0), and `split`. `Share` has only `store`; no mint, burn, or clawback path exists, and `split` / `join` conserve total value.
- **Frozen `Issuance`.** `new` returns `Issuance` unshared so the creating PTB can pass `&Issuance` into downstream constructors (such as pool creation) before calling `issuance.freeze()`. Once frozen, `&Issuance` reads bypass consensus.
- **Parent authorization.** `new` takes `&mut UID` directly; authorization is the parent module's responsibility. Using a shared identity object with a cap-gated `uid_mut` (such as `miso_music`'s `Composition` or `Recording`) is safe because only the cap holder can produce `&mut UID`, and downstream economic packages verify canonical `parent_id`, `supply`, and `decimals` before accepting an issuance. A cap holder who invokes `share::new` directly with non-canonical terms permanently occupies that parent's slot, so buyers of an admin cap should verify the object at `derive_address(parent_id)` before accepting custody.
- **Tokenization compatibility.** `unconfirmedlabs/tokenization` remains archived. Its `tokenization.move` module compiles unchanged against this restored API (`Issuance`, `Share`, `issuance.decimals()`, `join`, `split`); `tokenization::initialize` takes `&Issuance`, which works with frozen `Issuance` objects.
- **Build and test:**

```sh
sui move build -e testnet --lint --warnings-are-errors
sui move build -e mainnet --lint --warnings-are-errors
sui move test --coverage
```

Licensed under Apache-2.0.
