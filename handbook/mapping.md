# Mapping

A mapping says how one representation of a value becomes another, such as the JSON of an API and a type of your
contract. This chapter is for everyone who writes a contract. It explains the rules with examples. The rules themselves
are in the [mapping profile](../spec/profiles/mapping.md), and when the two differ, the profile is right. Numbers such as M3.5 point to them.

## At a glance

- **A key under `properties` always names a property of the target.** `source` always names one of the source.
  `direction` only says which way the values go: `toTarget`, `toSource` or `both`.
- **Properties with the same name correspond without an entry.** Enum members never do: you always list them.
- **A forgotten required property is an error.** So is an enum value that has nowhere to go. A forgotten
  *nullable* property is not: it stays null.

| I want to … | Use | Rule |
|---|---|---|
| give enum values their counterpart | `members: {RUSH: express}` | [M3.5](../spec/profiles/mapping.md#m3-presence-and-conversions) |
| catch all other enum values | `fallback: standard` | [M3.5](../spec/profiles/mapping.md#m3-presence-and-conversions) |
| rename a property | `note: {source: deliveryNote}` | [M2.8](../spec/profiles/mapping.md#m2-correspondence-and-coverage) |
| stop two equal names from corresponding | `ignore: [code]` | [M2.8](../spec/profiles/mapping.md#m2-correspondence-and-coverage) |
| turn flat properties into a nested object | `address.city: {source: city}` | [M2.10](../spec/profiles/mapping.md#m2-correspondence-and-coverage) |
| know whether the caller sent a property | `noteSent: {presence: note}` | [M3.11](../spec/profiles/mapping.md#m3-presence-and-conversions) |
| convert a value with my own function | `converter: {toTarget: dayInAmsterdam}` | [M3.7](../spec/profiles/mapping.md#m3-presence-and-conversions) |
| supply a value with my own code | `custom: true` | [M2.5](../spec/profiles/mapping.md#m2-correspondence-and-coverage) |

| When you write nothing | You get |
|---|---|
| `nulls` of a converter | `skip`: null stays null, and the converter is not called |
| `scope` of a converter | `element` for a list, set or map, `whole` for any other value |
| `onDuplicate` of a set or map | `reject`: a duplicate is an error |

## How do I map enum values?

A warehouse partner sends a priority with each request: `NORMAL`, `RUSH`, or `LEGACY` from its old system. The
[Shipment example](../examples/shipment/README.md) has a `Priority` with the members `standard` and `express`.

Before you read on: what do you expect to happen with `LEGACY`?

```yaml
mappings:
  - source: api#/components/schemas/WarehouseService
    target: WarehouseService
    direction: toTarget
    properties:
      priority:
        members: {NORMAL: standard, RUSH: express}
        fallback: standard
```

| The partner sends | Shipment gets | Because |
|---|---|---|
| `NORMAL` | `standard` | `members` says so |
| `RUSH` | `express` | `members` says so |
| `LEGACY` | `standard` | `fallback` catches every value that `members` does not list |

That `LEGACY` becomes `standard` is a choice of Shipment. Rialto only asks that you make a choice. Leave out
`fallback`, and the contract is rejected:

```text
error[RIALTO-P050] shipment.rialto.yaml:1308:5 #/mappings/50/properties/priority:
  'priority' leaves [LEGACY] of the values of
  api#/components/schemas/WarehouseService/priority without a
  counterpart; equal names do not correspond (M3.5)
```

You can repair it in two ways:

- Add `fallback: standard`. A value that the partner adds to its enum later becomes `standard` too.
- Add `LEGACY: standard` to `members`. When the partner adds a value later, the contract is rejected until you
  decide what it becomes.

**What do I have to declare?** That depends on whether each side is closed or open. A side is *closed* when its values
are all known: an enum of the contract, or a `string` schema with `enum`. It is *open* when other values can come:
an enum with `extensible: true`, or a `string` without `enum`.

| Values come from | They go to | Declare |
|---|---|---|
| a closed side | either | every value in `members`, or `fallback` for the rest |
| an open side | a closed side | `fallback` |
| an open side | an open side | `fallback`, or `unknown: keep` to keep the value as it is |

**Why.** Two enums can both have `draft` and mean something else by it: not yet sent, or not yet approved. A tool
cannot see that difference, so you state which members belong together.

**Watch out**

- Equal names do not help. Two enums with exactly the same members still need `members: {draft: draft, …}`.
- With `direction: both`, the values also travel back:
  - `members` is then one-to-one. With both `NORMAL: standard` and `LEGACY: standard`, nobody can tell what
    `standard` becomes on the way back.
  - `fallback` only works toward the target.
  - A closed source and an open target do not go together: a value that is added to the target has no counterpart in
    the source. The partner mapping above therefore only works with `toTarget`.
- A valid mapping can still be wrong. No tool notices when you write `RUSH: standard`.

Rule: [M3.5](../spec/profiles/mapping.md#m3-presence-and-conversions)

## How do I rename a property?

The API calls it `deliveryNote`, the domain calls it `note`:

```yaml
mappings:
  - source: api#/components/schemas/Shipment
    target: Shipment
    direction: both
    properties:
      note: {source: deliveryNote}
```

This one entry works both ways. Toward the target, `deliveryNote` fills `note`. Toward the source, `note` fills
`deliveryNote`.

**Why.** The key names the target whatever the direction is. Otherwise a `both` mapping would need every rename twice.

**Watch out**

- Forget the entry, and `note` gets no value. When `note` is required, the contract is rejected (`RIALTO-P025`).
  When it is nullable or has a default, **you get no error**, because a missing value is allowed there.
- Two entries cannot fill the same property.

Rules: [M2.3](../spec/profiles/mapping.md#m2-correspondence-and-coverage), [M2.8](../spec/profiles/mapping.md#m2-correspondence-and-coverage)

## How do I leave a property out?

Often you do nothing. A property that only the source has is not used when the values go to the target.

You need `ignore` when both sides have a property with the same name that means something else. Then `ignore` stops
them from corresponding, and the target property gets its value in another way:

```yaml
mappings:
  - source: api#/components/schemas/Product
    target: Product
    direction: toTarget
    properties:
      code: {custom: true}
    ignore: [code]
```

**Watch out**

- `ignore` does not make a required property optional. Without the entry with `custom: true`, this contract is
  rejected with `RIALTO-P025`, because `code` gets no value.
- With `direction: both`, the properties that the source requires need a value too.

Rules: [M2.2](../spec/profiles/mapping.md#m2-correspondence-and-coverage), [M2.8](../spec/profiles/mapping.md#m2-correspondence-and-coverage)

## How do I map a nested object?

Give the nested object a mapping of its own. The outer mapping finds it by itself:

```yaml
mappings:
  - {source: api#/components/schemas/Shipment, target: Shipment, direction: both}
  - {source: api#/components/schemas/Address, target: Address, direction: both}
```

**Why.** That two types are both called `Address` says nothing about what they mean. The second line states it once,
for every place where an address occurs.

**Watch out**

- Without the second line you get `RIALTO-P052`.
- The nested mapping has to go in the same direction as the outer one.
- In the API document, the property has to be a `$ref` to a schema with a name. A mapping cannot point at a schema
  that is written inline.

Rules: [M3.13](../spec/profiles/mapping.md#m3-presence-and-conversions), [M4.1](../spec/profiles/mapping.md#m4-nested-values-and-collections)

## How do I map a flat payload to a nested object?

The API sends `street` and `city` next to each other, and your type has an `address` that holds both. Use a key
with a path:

```yaml
mappings:
  - source: api#/components/schemas/Pickup
    target: Pickup
    direction: both
    properties:
      address.street: {source: street}
      address.city: {source: city}
```

```text
{"street": "Kade 1", "city": "Utrecht"}   ⇄   address: {street: "Kade 1", city: "Utrecht"}
```

**Watch out**

- The path has exactly two names, and its entry always has a `source`.
- The first name is a value object or an owned child, never a list, set or map.
- When none of the flat properties is sent, the whole `address` counts as not sent. A partial update then leaves it
  unchanged.

Rule: [M2.10](../spec/profiles/mapping.md#m2-correspondence-and-coverage)

## What happens to null, and to a property that is not sent?

They are two different things, and a mapping keeps them apart. For a partial update of the note of a shipment:

| The caller sends | It means |
|---|---|
| `{}` | leave the note as it is |
| `{"note": null}` | clear the note |
| `{"note": "Gate B"}` | set the note |

**When null has no place to go.** If the API allows null for a property and your type does not, the contract is rejected
with `RIALTO-P051`. Every call that sends null would fail, so the contract is wrong, and not the call. Choose what is
true:

- null means something: make the property `nullable: true`;
- null never comes: remove it from the API document;
- null means something else: let a converter with `nulls: pass` decide what it becomes.

**When your code has to know whether a property was sent.** Add a flag to the type:

```yaml
mappings:
  - source: api#/components/schemas/PatchNote
    target: PatchNote
    direction: toTarget
    properties:
      noteSent: {presence: note}
```

`noteSent` is true when the caller sent `note`, also when it sent null.

**Watch out**

- A null never becomes an empty text, an empty list or a default by itself.
- You do not need `presence` for the update itself. It is only for code that has to know the difference.

Rules: [M3.2](../spec/profiles/mapping.md#m3-presence-and-conversions), [M3.4](../spec/profiles/mapping.md#m3-presence-and-conversions), [M3.11](../spec/profiles/mapping.md#m3-presence-and-conversions), [M3.12](../spec/profiles/mapping.md#m3-presence-and-conversions)

## Which types fit together?

Types fit together when their JSON is the same kind of value. These are the ones you use most:

| In your contract | In the API document |
|---|---|
| `string` | `string`, with any `format` |
| `uuid` | `string` with `format: uuid` or without a format |
| `date` | `string` with `format: date` or without a format |
| `instant` | `string` with `format: date-time` or without a format |
| `int32` | `integer`, or `number` without `format: float` |
| `decimal` | `integer`, `string`, or `number` without `format: float` or `double` |
| `list<T>`, `set<T>` | `array` whose items fit `T` |

The full table is in [M3.13](../spec/profiles/mapping.md#m3-presence-and-conversions). Any other pair is rejected with `RIALTO-P052`, unless you convert it yourself. A
`date-time` does not fit a `date`, for example: which day it is depends on the time zone. A converter of your own
makes that choice:

```yaml
mappings:
  - source: api#/components/schemas/Delivery
    target: Delivery
    direction: toTarget
    properties:
      day: {converter: {toTarget: dayInAmsterdam}}
```

**Watch out**

- A pair that fits can still fail for one value. An `int32` cannot hold 3000000000. That call then fails: the number is
  never cut off or wrapped around.
- A `number` with `format: double` does not fit a `decimal`, because a double cannot hold every decimal number.

Rules: [M3.3](../spec/profiles/mapping.md#m3-presence-and-conversions), [M3.4](../spec/profiles/mapping.md#m3-presence-and-conversions), [M3.13](../spec/profiles/mapping.md#m3-presence-and-conversions)

## How do I use my own code?

| | `converter` | `custom: true` |
|---|---|---|
| Use it when | one property becomes one other property | the value comes from somewhere else, or from several properties |
| You write | a function that gets the value | the code that supplies the value |
| The contract holds | the name of the function | only that the value is yours |

The contract names a converter, such as `dayInAmsterdam`. Your generator documents how it finds the function with that
name.

**Watch out**

- Each direction has its own converter: `{toTarget: parse, toSource: format}`. The way back is never guessed.
- A converter does not see null, unless you declare `nulls: pass`.
- On a list, a converter gets each element. Declare `scope: whole` to get the list itself.
- When the code for `custom: true` is missing, the build fails. Nothing is made up in its place.

Rules: [M2.4](../spec/profiles/mapping.md#m2-correspondence-and-coverage), [M2.5](../spec/profiles/mapping.md#m2-correspondence-and-coverage), [M3.7](../spec/profiles/mapping.md#m3-presence-and-conversions), [M3.9](../spec/profiles/mapping.md#m3-presence-and-conversions)

## What happens to lists and sets?

A list keeps its order and its number of elements. An element that fails is reported with its index, and never left out.
A list that is null and a list that is empty stay different.

A set holds each value once, so you decide what a duplicate means:

```yaml
mappings:
  - source: api#/components/schemas/Shipment
    target: Shipment
    direction: toTarget
    properties:
      serviceCodes: {onDuplicate: keepFirst}
```

**Watch out**

- Without `onDuplicate`, a duplicate makes the call fail. Dropping it without a word would lose information.

Rules: [M4.3](../spec/profiles/mapping.md#m4-nested-values-and-collections), [M4.4](../spec/profiles/mapping.md#m4-nested-values-and-collections), [M4.5](../spec/profiles/mapping.md#m4-nested-values-and-collections)

## How do I map a union?

Declare which variants belong together, and give each pair of variants a mapping of its own:

```yaml
mappings:
  - source: api#/components/schemas/Payment
    target: Payment
    direction: both
    variants: {CARD: card, INVOICE: invoice}
  - {source: api#/components/schemas/CardPayment, target: CardPayment, direction: both}
  - {source: api#/components/schemas/InvoicePayment, target: InvoicePayment, direction: both}
```

The names under `variants` are the values of the discriminator, the property that says which variant it is.

**Watch out**

- Equal values do not correspond by themselves, as with enums: `{card: card}` is needed too.
- A variant without properties also needs a mapping.
- Both mistakes give `RIALTO-P050`, the code of enum mappings. The number at the end of the message tells them apart:
  M3.10 is about a union, M3.5 about an enum.

Rule: [M3.10](../spec/profiles/mapping.md#m3-presence-and-conversions)

## I got an error. What now?

| Code | What is wrong | Read |
|---|---|---|
| `RIALTO-P025` | A required property gets no value, or a name does not exist | [rename](#how-do-i-rename-a-property), [leave out](#how-do-i-leave-a-property-out) |
| `RIALTO-P039` | A `presence` flag that cannot work | [null and not sent](#what-happens-to-null-and-to-a-property-that-is-not-sent) |
| `RIALTO-P050` | An enum value or a variant has no counterpart | [enum values](#how-do-i-map-enum-values), [unions](#how-do-i-map-a-union) |
| `RIALTO-P051` | A null can come in and has nowhere to go | [null and not sent](#what-happens-to-null-and-to-a-property-that-is-not-sent) |
| `RIALTO-P052` | Two types do not fit together, or a nested object has no mapping | [types](#which-types-fit-together), [nested objects](#how-do-i-map-a-nested-object) |

All codes are in the [standard diagnostic codes](../spec/contract.md#standard-diagnostic-codes).

## Not in this chapter

- **A stored version as an ETag** (`version: stored`, [M2.9](../spec/profiles/mapping.md#m2-correspondence-and-coverage)): it needs the persistence profile, which is not
  published yet.
- **Schemas composed with `allOf`, `anyOf` or `oneOf`**: [M2.8](../spec/profiles/mapping.md#m2-correspondence-and-coverage) and [M3.13](../spec/profiles/mapping.md#m3-presence-and-conversions) say what counts.
- **Enum values in lists and maps**: `members` then relates the elements or the values ([M3.5](../spec/profiles/mapping.md#m3-presence-and-conversions)).
- **What a generator has to do and document**: [M1](../spec/profiles/mapping.md#m1-selection) and
  [M5](../spec/profiles/mapping.md#m5-failures-and-output).
