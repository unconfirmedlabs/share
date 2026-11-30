# share

Native, fixed-supply, ID-bound shares scoped to a parent Sui object. Two modules separate identity from held units: `share::issuance` derives one permanent `Issuance` per parent under `IssuanceKey()`, and `share::share` defines linear `Share` values bound to that issuance without requiring a per-asset coin type or package publish. The package is parent-agnostic and has no dependencies beyond the Sui framework.

## What it stores

- **`share::issuance::Issuance`** (`key`): derived from `parent: &mut UID` under `IssuanceKey()`. Stores `parent_id: ID`, `supply: u64`, and `decimals: u8`. Permanent: no deletion path and no `uid_mut` are exposed, so a parent has at most one issuance ever. Frozen via `issuance.freeze()`.
- **`share::issuance::IssuanceKey()`** (`copy, drop, store`): package-private derivation key claiming the parent's single issuance slot.
- **`share::share::Share`** (`store`): stores `issuance_id: ID` and `value: u64`. Has no `key`, `copy`, or `drop`; holders store shares inside an application container (for example a stake object).

## API

### `share::issuance`

| Function | Description | Aborts |
|---|---|---|
| `new(parent, supply, decimals)` | Claims `IssuanceKey()` on `parent`, emits `IssuanceCreatedEvent`, and returns `(Issuance, Share)` with the full `supply`. | `EZeroSupply`, `derived_object::EObjectAlreadyExists` |
| `freeze_issuance(self)` | Freezes `Issuance` (`issuance.freeze()`). | — |
| `zero(self)` | Returns a zero-value `Share` bound to `self`. | — |
| `derive_address(parent_id)` | Deterministic `address` of the parent's `Issuance` (`derived_object::derive_address`). | — |
| `parent_id(self)` | `ID` of the parent object. | — |
| `supply(self)` | Total fixed supply in base units (`u64`). | — |
| `decimals(self)` | Display precision (`u8`). | — |

### `share::share`

| Function | Description | Aborts |
|---|---|---|
| `zero(issuance_id)` | Returns a zero-value `Share` bound to `issuance_id`. | — |
| `join(self, share)` | Merges `share` into `self` and returns the new total. | `EIssuanceMismatch` |
| `split(self, amount)` | Splits `amount` units off `self` into a new `Share`. | `ENotEnough` |
| `destroy_zero(self)` | Consumes a zero-value `Share`. | `ENonZero` |
| `issuance_id(self)` | `ID` of the share's `Issuance`. | — |
| `value(self)` | Unit balance held by `self` (`u64`). | — |

## Events

| Event | Module | When | Payload |
|---|---|---|---|
| `IssuanceCreatedEvent` | `share::issuance` | `issuance::new` claims a parent's issuance | `issuance_id: ID`, `parent_id: ID`, `supply: u64`, `decimals: u8` |

## Errors

| Code | Constant | Module | Condition |
|---|---|---|---|
| 0 | `EZeroSupply` | `share::issuance` | `issuance::new` called with `supply == 0`. |
| — | `sui::derived_object::EObjectAlreadyExists` | `sui::derived_object` | `issuance::new` called on a parent that already claimed an issuance. |
| 0 | `ENotEnough` | `share::share` | `split` requested more than `self.value`. |
| 1 | `EIssuanceMismatch` | `share::share` | `join` received a `Share` from another `Issuance` (including zero values). |
| 2 | `ENonZero` | `share::share` | `destroy_zero` received a non-zero `Share`. |

## Dependencies

None beyond the implicit `std` and `sui` framework packages.

## Integrator notes

- **One issuance per parent, ever.** `issuance::new` claims `IssuanceKey()` on the parent's `UID` via `derived_object::claim`. Because `Issuance` exposes neither deletion nor `uid_mut`, the slot can never be released or re-claimed.
- **Fixed supply and conservation.** `Share` values come only from `issuance::new` (via `public(package) fun share::new` for the entire supply), `zero` (0), and `split`. `Share` has only `store`; no mint, burn, or clawback path exists, and `split` / `join` conserve total value.
- **Frozen `Issuance`.** `issuance::new` returns `Issuance` unshared so the creating PTB can pass `&Issuance` into downstream constructors (such as pool creation) before calling `issuance.freeze()`. Once frozen, `&Issuance` reads bypass consensus.
- **Parent authorization.** `issuance::new` takes `&mut UID` directly; authorization is the parent module's responsibility. Using a shared identity object with a cap-gated `uid_mut` (such as `miso_music`'s `Composition` or `Recording`) is safe because only the cap holder can produce `&mut UID`, and downstream economic packages verify canonical `parent_id`, `supply`, and `decimals` before accepting an issuance. A cap holder who invokes `issuance::new` directly with non-canonical terms permanently occupies that parent's slot, so buyers of an admin cap should verify the object at `issuance::derive_address(parent_id)` before accepting custody.
- **Tokenization compatibility.** `unconfirmedlabs/tokenization` remains archived. Its `tokenization.move` module needs only its import updated from `share::share::Issuance` to `share::issuance::Issuance`; `tokenization::initialize` takes `&Issuance`, which works with frozen `Issuance` objects.
- **Build and test:**

```sh
sui move build -e testnet --lint --warnings-are-errors
sui move build -e mainnet --lint --warnings-are-errors
sui move test --coverage
```

Licensed under Apache-2.0.
