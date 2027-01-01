# Types

Every property of a contract has a type: a built-in type, a collection, or a type declared under `types`. This guide
explains the types of the contract format, the one JSON form each has, and what a tool rejects. It is for contract
authors and for builders of Rialto tooling. It is informative: the rules are those of
[K2](../../spec/contract.md#k2-types) and the section [Types](../../spec/contract.md#types), and this guide cites them
rather than repeating them.

## Why

A backend and a frontend only agree on a value if they agree on its text. Amounts of money and identifiers break
silently when a JSON parser turns them into doubles. "09:00 in Amsterdam", "09:00+01:00" and "08:00Z" are different
facts once daylight saving time changes.

The types of the contract format give every value one JSON representation, with four properties:

- **One form per type.** The forms are those of existing standards: RFC 3339, RFC 9557, ISO 8601, RFC 4648 and
  RFC 8259. A generator writes that form, and reads the other forms of a date or time that standard libraries write
  for the same value (K2.13).
- **Exact values.** An `int64` or a `decimal` never passes through binary floating point (K2.1). A `decimal(p,s)` value
  that does not fit is rejected, not rounded (K2.2).
- **No implicit conversions.** An `instant`, an `offsetDateTime` and a `zonedDateTime` are different types, and the
  local types `date`, `localTime` and `localDateTime` are not points in time (K2.3, K2.4).
- **Alternatives that can be decoded.** An enum is closed or extensible (K2.7); a union names its variant in a
  discriminator (K2.8).

## How it works

### Built-in types

| Type | Values | JSON representation |
|---|---|---|
| `boolean` | true, false | `true`, `false` |
| `int32`, `int64` | signed integers of that width | number; an `int64` may be a string where OpenAPI says so |
| `decimal`, `decimal(p,s)` | exact decimal number, optionally with at most `p` digits of which `s` after the point | number or string, as OpenAPI says |
| `float64` | IEEE 754 binary64, without NaN and infinities | number |
| `string` | Unicode text | string |
| `uuid` | UUID (RFC 9562) | string, lowercase on output |
| `date` | calendar date | `2026-10-31` |
| `localTime` | local time of day, to the nanosecond | `09:30:00` |
| `localDateTime` | date and time without offset or zone, to the nanosecond | `2026-10-31T09:30:00` |
| `instant` | point in time, to the nanosecond | RFC 3339 `date-time`, written in UTC with `Z` |
| `offsetDateTime` | point in time with its UTC offset | `2026-10-31T09:30:00+01:00` |
| `zonedDateTime` | point in time in a time zone | `2026-10-31T09:30:00+01:00[Europe/Amsterdam]` |
| `duration` | exact amount of time, to the nanosecond | days, hours, minutes and seconds only: `P1DT2H30M` |
| `period` | calendar amount | years, months and days only: `P1Y2M10D` |
| `bytes` | binary data | base64 |
| `json` | any JSON value, not interpreted | the value itself |
| `binary` | a stream of bytes with a media type, such as a photo or a PDF | none: a whole request or response body, or a part of `multipart/form-data` |

The full table, with the standard behind each form, is in [Types](../../spec/contract.md#types). An OpenAPI document
may only narrow a form, for example by sending an `int64` as a string.

### Dates and times: written strictly, read leniently

A contract is implemented on several platforms, and the standard date and time library of each writes the same value
in its own detail: one leaves out seconds that are zero, another writes a fraction in groups of three digits, or
leaves out a zone that is a fixed offset. A generator therefore writes one form, and reads each form that such a
library writes for a valid value ([dates and times on the wire](../../spec/contract.md#dates-and-times-on-the-wire),
K2.13). It never accepts a value that is not valid (K2.14).

| Written | Also read |
|---|---|
| `09:30:00` | `09:30` |
| `09:30:00.12` | `09:30:00.120` |
| `2026-10-31T08:30:00Z` (an `instant`) | `2026-10-31t08:30z`, `2026-10-31T09:30:00+01:00` |
| `…+01:00[+01:00]` (a `zonedDateTime`) | `…+01:00`, `…+01:00[UTC+01:00]` |
| `…+01:00[Europe/Amsterdam]` | `…+01:00[!Europe/Amsterdam]`, `…+01:00[Europe/Amsterdam][u-ca=iso8601]` |
| `-PT1M30S` | `PT-1M-30S` |
| `P1DT2H` | `PT26H`, `P1DT2H0M` |
| `PT0S` | `P0D`, `PT0.000S` |
| `P14D` | `P2W` |

Two equal values are always written as the same text. The vectors in
[`examples/types/date-time-values.json`](../../examples/types/date-time-values.json) list, per type, what is read,
what is written for it, and what is rejected; a generator can test itself against them.

### Type expressions

The `type` of a property is a type expression, following the
[rules for type expressions](../../spec/contract.md#types) of the specification (K2.12):

| Expression | Meaning |
|---|---|
| `string`, `decimal(8,3)`, … | a built-in type |
| `Shipment` | a type declared under `types`; a name starts with an uppercase letter |
| `list<T>` | ordered elements |
| `set<T>` | unique elements |
| `map<K, V>` | `K` is `string`, `uuid`, `int32`, `int64`, `date` or an enum, not a value object |
| `list<T?>`, `set<T?>`, `map<K, V?>` | the elements or values may be null |

- **One level.** The element, key and value of a collection are a built-in type or a named type. Collections of
  collections are not supported in this version.
- **Map keys.** A key is written as its JSON string form when it is used as an object key.
- **Spaces.** Only after the comma of a map, and only one: `map<string, int32>` and `map<string,int32>` are the
  same type. `list< string >` and `decimal(8, 3)` are rejected.
- **Nullability.** A `?` belongs after a type argument only. Whether a property itself may be null is its own key,
  `nullable` (default false). Whether it may be absent is a property of a shape or operation, declared separately
  ([C3.1](../../spec/core.md#c3-presence-nullability-and-defaults)).

```yaml
types:
  Parcel:
    kind: entity
    identity: [id]
    properties:
      id: {type: uuid}
      weight: {type: "decimal(8,3)"}
      tags: {type: "set<string>"}
      notes: {type: "list<string?>"}
      labels: {type: "map<string, string>"}
      deliveredAt: {type: instant, nullable: true}
```

### Named types, enums and unions

Named types are declared under `types` with a `kind`: `entity`, `value`, `enum`, `union` or `projection`.

```yaml
types:
  PaymentMethod: {kind: enum, members: [card, invoice], extensible: true}
  Payment:
    kind: union
    discriminator: method
    variants: {card: CardPayment, invoice: InvoicePayment}
```

- **An enum** lists its `members`. A closed enum rejects any other value. An enum with `extensible: true` keeps a value
  that is not a member, and generated code tells it apart from the declared members (K2.7).
- **A union** is one of its `variants`. Per variant, the key is the value of the `discriminator` property on the wire.
  Encoding writes that value; decoding selects the variant by it and rejects an unknown value (K2.8). A variant need
  not declare the discriminator as a property; when it does, its type is `string`.

### Constraints

A property can carry constraints such as `maxLength`, `minimum` or `pattern`, with the semantics of JSON Schema
validation. A `binary` declares `maxSize`, and optionally `mediaTypes`. A `json` value has no constraints (K2.10). The
full list is in [Types](../../spec/contract.md#types).

## Scenarios

| You want to model | Use | On the wire |
|---|---|---|
| An amount of money | `decimal(p,s)` | a number or string, as OpenAPI says; never through binary floating point (K2.1) |
| An identifier that needs 64 bits | `int64` | a number, or a string where OpenAPI says so (K2.1) |
| A number with IEEE 754 semantics | `float64` | a number; never NaN or infinite (K2.9) |
| The moment something happened, such as a payment | `instant` | `date-time` in UTC with `Z` (K2.3) |
| A moment as the clock of the sender showed it | `offsetDateTime` | `2026-10-31T09:30:00+01:00`, offset kept (K2.3) |
| An appointment in a place, which follows the rules of its time zone | `zonedDateTime` | `2026-10-31T09:30:00+01:00[Europe/Amsterdam]`, zone kept (K2.3) |
| A calendar date, a local time of day | `date`, `localTime` | `2026-10-31`, `09:30:00` |
| A date and time without offset or zone | `localDateTime` | `2026-10-31T09:30:00` |
| An exact amount of time | `duration` | `P1DT2H30M` |
| A calendar amount | `period` | `P1Y2M10D` |
| Binary data inside a JSON value | `bytes` | base64 |
| A stream of bytes with a media type, such as a photo or a PDF | `binary` | not JSON: a whole body, or a part of `multipart/form-data` (K2.11) |
| Data without a schema of its own, such as the raw response of another system | `json` | the same JSON value (K2.10) |
| A fixed set of values that gains members over time | an enum with `extensible: true` | an unknown member is preserved (K2.7) |
| One of several types | a union with a `discriminator` | the variant's value in the discriminator property (K2.8) |
| Values by key | `map<K, V>` | a JSON object; each key in its JSON string form |

## Edge cases

### In the contract

| Situation | What happens |
|---|---|
| A type names no declared type: `owner: {type: Person}` | `RIALTO-K004` ([`invalid/unknown-type.yaml`](../../examples/contracts/invalid/unknown-type.yaml)). |
| A map key is a named type that is not an enum: `map<Point, string>`, also a wrapper such as `map<ThingId, string>` | `RIALTO-K006` ([`invalid/map-key.yaml`](../../examples/contracts/invalid/map-key.yaml)). |
| A map key is a built-in type that is not allowed: `map<boolean, string>` | `RIALTO-K006`. |
| A `decimal(p,s)` with more digits after the point than in total: `decimal(2,3)` | `RIALTO-K006` ([`invalid/decimal-scale.yaml`](../../examples/contracts/invalid/decimal-scale.yaml)). |
| A collection of collections: `list<list<string>>` | `RIALTO-K006` ([`invalid/type-expression.yaml`](../../examples/contracts/invalid/type-expression.yaml)). |
| A `?` on the type itself: `string?` | `RIALTO-K006`. Write `nullable: true`. |
| A space inside a type expression other than after the comma of a map: `list< string >`, `decimal(8, 3)` | `RIALTO-K006` ([`invalid/type-expression-space.yaml`](../../examples/contracts/invalid/type-expression-space.yaml)). |
| `decimal(0,0)` | `RIALTO-K006`: a decimal has at least one digit. |
| `decimal(10)` or `decimal(010,2)` | `RIALTO-K006` ([`invalid/decimal-form.yaml`](../../examples/contracts/invalid/decimal-form.yaml)): the scale is always written, and neither number has a leading zero. A whole number is `decimal(10,0)`. |
| `wraps: decimal(39,2)` on a value | `RIALTO-K006` ([`invalid/decimal-wraps.yaml`](../../examples/contracts/invalid/decimal-wraps.yaml)): `wraps` follows the same rules. |
| `decimal(39,2)` | `RIALTO-K006` ([`invalid/decimal-precision.yaml`](../../examples/contracts/invalid/decimal-precision.yaml)): at most 38 digits. A plain `decimal` has no limit. |
| A `binary` as an element or map value: `list<binary>`, `map<string, binary>` | `RIALTO-P021` (K2.11, [`invalid/binary-in-list.yaml`](../../examples/contracts/invalid/binary-in-list.yaml)). |
| A `binary` without `maxSize`, as a query field, or in a type or shape an operation carries as JSON | `RIALTO-P021` (K2.11). |
| An integer in the contract above 2147483647, such as `maxLength: 99999999999999` | The JSON Schema limits counts such as `minLength`, `maxLength`, `minItems`, `maxItems` and `maxSize` to 32-bit integers: `RIALTO-K002` ([`invalid/integer-overflow.yaml`](../../examples/contracts/invalid/integer-overflow.yaml)). |
| A `json` property as a query field | `RIALTO-P003` (K2.10). |
| A union variant declares the discriminator with a type other than `string`, or two variants share a discriminator value | `RIALTO-P012` (K2.8). |
| A union with one variant, or an enum without members or with a member twice | The JSON Schema requires at least two variants and at least one member, each once: `RIALTO-K002`. |
| Union variants that mix entities and value objects, or a variant that is a union | `RIALTO-P002`. |

### In values

| Situation | What happens |
|---|---|
| A `decimal(p,s)` value with too many digits | Rejected with code `precision`; never rounded (K2.2). It is judged as written with exactly `s` fraction digits, so `1.50` is a `decimal(2,1)` and `12` is not. |
| An `int64` or `decimal` value that is a JSON number | Represented exactly, not through binary floating point (K2.1). |
| A `float64` that is NaN or infinite | Never produced; encoding one fails (K2.9). |
| A `duration` with years or months, a `period` with hours | Rejected (K2.5). |
| A time without seconds, such as `09:30` | Read as `09:30:00`, and written so (K2.13). |
| A `zonedDateTime` without a zone, such as `2026-10-31T09:30:00+01:00` | Read with the offset as its zone, and written as `…+01:00[+01:00]` (K2.13). |
| A year outside 0001..9999, also in UTC, a second 60, a fraction of more than nine digits, an offset beyond ±14:00 | Rejected, never rounded (K2.14). `0001-01-01T00:30:00+01:00` is rejected: in UTC it is in the year 0000. |
| A part of a `period` beyond 2^31 − 1, such as `P2147483648D` or `P306783379W` | Rejected: weeks count as days (K2.14). |
| An offset with seconds, such as `1930-05-01T12:00:00+00:19:32`, also for an `instant` | Rejected: an offset is a whole number of minutes (K2.14). Send such a moment as an `instant` in UTC. |
| A `zonedDateTime` whose zone is another fixed offset, such as `…+01:00[+02:00]` | Rejected (K2.14). |
| Suffix tags without a zone, such as `…+01:00[u-ca=iso8601]` | Rejected: tags are read only after a zone (K2.13). `…+01:00[+01:00][u-ca=iso8601]` is read. |
| A zone name in another case, such as `[europe/amsterdam]` | Kept as written, another value than `[Europe/Amsterdam]`; the side that holds the time zone database checks the name (K2.15). |
| A zone name the time zone database does not know, or an offset that does not fit the zone, such as `…+02:00[Europe/Amsterdam]` in winter | Rejected by code that holds the database, never corrected (K2.15). Code without it reads the zone as written. |
| A `-` before one part of a `duration` only, also when another part is zero, such as `PT0H-30M` | Rejected: the parts have a `-` all or none (K2.13). |
| `+00:00` or `-00:00` in an `offsetDateTime` | Read as UTC, and written as `Z` (K2.13). |
| A `period` with parts of two signs, such as `P1Y-2M` | Rejected: not every platform can hold it (K2.14). |
| A `duration` beyond ±9 223 372 036.854775807 s (2^63 − 1 ns, some 292 years), such as `P106752D` | Rejected: not every platform can hold it (K2.14). |
| A value finer than the date and time type of a platform keeps | Kept to the nanosecond, with a representation of its own (K2.14). |
| An `instant` is written | Always in UTC with `Z` (K2.3). |
| A `date` or `localDateTime` turned into a point in time | Only with a declared time zone (K2.4). |
| A value of a closed enum that is not a member | Rejected (K2.7). |
| A value of an extensible enum that is not a member | Preserved through decoding and encoding, and distinguishable from the members (K2.7). |
| A union value with an unknown discriminator value | Rejected (K2.8). |
| A `json` value is decoded and encoded again | The same JSON value: numbers keep their exact value, no member is added or dropped (K2.10). |
| A `pattern` on a platform whose regular expressions differ from ECMA-262 | Translated faithfully, or rejected by the generator (K2.6). |

## Design decisions

From the [rationale](../../spec/contract.md#rationale) of the specification:

- **One JSON form per type (K2).** A backend and a frontend only agree on a value if they agree on its text. RFC 3339,
  RFC 9557, ISO 8601 and RFC 4648 already define these forms.
- **An uninterpreted `json` type (K2.10).** Some data, such as the raw response of another system kept for later
  processing, has no schema of its own. A typed contract can only carry it as opaque JSON, and saying so is better
  than a string with JSON inside.
- **Exact numbers (K2.1, K2.2).** Amounts of money and identifiers break silently when a JSON parser turns them into
  doubles. Rounding hides the error instead of reporting it.
- **Decimals up to 38 digits (K2.12).** The largest precision the common SQL databases store, so a valid contract can
  be stored on each of them. A plain `decimal` has no limit.
- **Write strictly, read leniently, accept only valid values (K2.13).** The standard date and time libraries of
  common platforms agree on the values but not on every detail of the text. Rejecting their forms would make the
  default output of a platform invalid; reading them, and writing one form they all read, lets the defaults work
  together.
- **Values that every platform holds (K2.14).** A value one platform cannot hold fails there, far from where it was
  made. Rejecting it where it is written puts the error at its source.
- **Offsets in whole minutes (K2.14).** RFC 3339 and RFC 9557 write an offset in hours and minutes only, and common
  libraries read no other. An offset with seconds occurs only in local mean time, before standard time was adopted.
- **Years 0001..9999 and offsets within ±14:00 (K2.14).** Several common date and time types and databases have no
  year 0000 and no offset beyond ±14:00, and no zone has such an offset today.
- **No silent correction of a zone (K2.15).** Moving an offset that does not fit its zone changes the clock that was
  sent, and the receiver cannot tell.
- **Instant, offset, zone and local time are different types (K2.3, K2.4).** "09:00 in Amsterdam", "09:00+01:00" and
  "08:00Z" are different facts once daylight saving time or a meeting place changes. Converting implicitly loses the
  difference. A contract therefore names the type, not a general date-time.
- **`localTime`, and no type for a time with an offset (K2.3).** The name says what `localDateTime` says: no offset.
  It also keeps the type apart from `format: time` of JSON Schema, RFC 3339 `full-time`, which always has an offset.
  In OpenAPI a `localTime` is a `string` with `format: time-local`, and a `localDateTime` one with
  `format: date-time-local` (M3.13f). A time with an offset and without a date names no point in time, because
  daylight saving time changes the offset of a zone: "09:00 in Amsterdam" is `+01:00` in winter and `+02:00` in
  summer. Few platforms have a type for it, and such a value is a `string`.
- **Extensible enums (K2.7).** A client released before a new member was added must keep working. Preserving the
  unknown value is what makes adding members a compatible change.
- **Unions with a discriminator (K2.8).** It is how OpenAPI (`oneOf` with `discriminator`) and most languages (sealed
  types) express alternatives; decoding by trial is ambiguous. The discriminator belongs to the union and the wire,
  not to the variants: in Kotlin and Dart the variant's class already is the distinction.
- **Type expressions checked by the tool, not the schema (K1.7, K2.12).** A schema pattern can only say that a type is
  wrong; the tool can say why, with `RIALTO-K006` or `RIALTO-P021` at the property, and report the other findings of
  the contract in the same run.

## Requirements

| Requirement | In short |
|---|---|
| [K2.1](../../spec/contract.md#k2-types) | Every scalar value exactly; `int64` and `decimal` never through binary floating point |
| [K2.12](../../spec/contract.md#k2-types) | A type expression follows the rules for type expressions; otherwise `RIALTO-K006` |
| [K2.2](../../spec/contract.md#k2-types) | A `decimal(p,s)` value that does not fit is rejected with `precision`, not rounded |
| [K2.3](../../spec/contract.md#k2-types) | `instant` in UTC with `Z`; offset and zone kept; no conversion between them unless declared |
| [K2.4](../../spec/contract.md#k2-types) | Local types to or from a point in time only with a declared time zone |
| [K2.5](../../spec/contract.md#k2-types) | No years or months in a `duration`, no time in a `period` |
| [K2.6](../../spec/contract.md#k2-types) | `pattern` translated faithfully from ECMA-262, or rejected |
| [K2.7](../../spec/contract.md#k2-types) | A closed enum rejects non-members; an extensible enum preserves them |
| [K2.8](../../spec/contract.md#k2-types) | Distinct discriminator values; encode and decode by the discriminator |
| [K2.9](../../spec/contract.md#k2-types) | No NaN or infinite `float64` |
| [K2.10](../../spec/contract.md#k2-types) | A `json` value passes through unchanged; no constraints; not a query field |
| [K2.11](../../spec/contract.md#k2-types) | A `binary` has `maxSize`, is not in a collection, map value or query field, and is not carried as JSON |
| [K2.13](../../spec/contract.md#k2-types) | A date or time is written in one form, and read in each form that standard libraries write for it |
| [K2.14](../../spec/contract.md#k2-types) | Only values that every platform holds, to the nanosecond, a `duration` within 2^63 − 1 ns; another is rejected, never rounded |
| [K2.15](../../spec/contract.md#k2-types) | Code with a time zone database rejects an unknown zone or an offset that does not fit it, and never corrects it |

| Code | Meaning |
|---|---|
| `RIALTO-K002` | The contract violates the JSON Schema, such as a type that is not a string or an integer above 2147483647 |
| `RIALTO-K004` | A type names no declared type |
| `RIALTO-K006` | Invalid type expression, such as an unknown scalar, a nested collection, `?` outside a collection, or a map key that is not an allowed scalar or enum |
| `RIALTO-P002` | Union variants mix entities and value objects, or a variant is a union |
| `RIALTO-P003` | A query field is `json`, or otherwise not a supported field |
| `RIALTO-P012` | A union variant declares the discriminator with a type other than `string`, or variants share a discriminator value |
| `RIALTO-P021` | A `binary` without `maxSize`, in a collection or map value, as a query field, or carried as JSON |

All codes are in the [standard diagnostic codes](../../spec/contract.md#standard-diagnostic-codes).
