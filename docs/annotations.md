# Annotations

This page lists the annotations the tooling of Rialto uses for code-first authoring, the same in every language. It
is informative: the [specification](../spec/overview.md) defines what a contract means, and the tooling of each
language documents its export, such as [rialto-jvm](https://github.com/buijs-dev/rialto-jvm) for Kotlin and Java.

## Purpose

You can write a contract by hand. You can also annotate your code and let an exporter write the contract for you.
The annotations describe your domain: its `types` and its `shapes` (the [domain profile](../spec/profiles/domain.md)).

Take this Kotlin class:

```kotlin
@Entity
data class Shipment(
    @Identity val id: ShipmentId,
    @Length(maxLength = 280) val note: String?,
)
```

The exporter turns it into:

```yaml
types:
  Shipment:
    kind: entity
    identity: [id]
    properties:
      id: {type: ShipmentId}
      note: {type: string, nullable: true, maxLength: 280}
```

Notice what the annotations leave out. The name `Shipment` comes from the class. `nullable` comes from `String?`. A
description would come from the KDoc. The annotations only add what the code can't say by itself.

They also do nothing at runtime. Where a language allows it, they don't even end up in the compiled code. `@Length`
states a fact in the contract, and the code generated from that contract enforces it.

Put them on your core models. Validation at the edge, such as on a REST model, is the generator's job, and it may use
the validation library of its platform there. The exporter ignores the annotations of such libraries. When two places
state the same constraint, they drift apart sooner or later.

Not everything fits in an annotation. You write `sources` and `mappings` in a base contract, and the export merges
your annotations into it (mixed authoring).

## Naming

Every annotation is named after a term of the specification. If you know the specification, you know the
annotations. If you read the code, you know which key an annotation writes. Eight rules decide the names.

**1. Use the term of the specification.** Take the kind, the key or another term, in the singular, with a capital
first letter:

- `requiredWhen` becomes `RequiredWhen`, and `pattern` becomes `Pattern`.
- The kind `projection` becomes `Projection`.
- The type `decimal(p,s)` becomes `Decimal`.
- One of the `variants` is a `Variant`.
- The source path of a projection property is its `Source`.

**2. A key with a fixed set of values may get one annotation per value.** `relation: owned` becomes `Owned`, and
`relation: reference` becomes `Reference`.

**3. One annotation may carry a family of keys.** Its arguments then use the names of those keys. `Length` carries
`minLength` and `maxLength`. `Range` carries the bounds, from `minimum` to `multipleOf`. `Items` carries `minItems`,
`maxItems` and `uniqueItems`.

**4. The argument named after the annotation is its main argument.** Where the language allows it, you write it
without a name: `Pattern("^[A-Z]{3}$")`. Java names every argument, so there it is `value`.

**5. Avoid the names of a language's core.** The core is what a language knows without an import: `java.lang`, the
default imports of Kotlin and `dart:core`. `Enum` is a class in the core of Java, Kotlin and Dart, so the kind `enum`
becomes `Enumeration`, in every language. A name that an import only hides, as in Dart, is no clash.

**6. Rename for a clash with a library only when the specification has an equally exact term.** The kind `value`
becomes `ValueObject`, the term of the domain profile and of its capability `domain.value-object`. `Entity` stays,
because the specification has no other word for it.

**7. A constant keeps the value of the specification, written the way the language writes constants.** `business` is
`BUSINESS` in Kotlin and Java, and `business` in Dart.

**8. An enumeration of arguments is named after its key.** The `phase` of a default gives `Phase`. When the
annotation already has that name, add `Kind`: the `role` of `Role` is a `RoleKind`.

The tooling of Rialto, such as rialto-jvm, uses exactly these names, and its tests check its annotations against the
tables below. Other tools may choose their own names. We recommend these rules, so that a reader of the specification
recognizes the annotations in any language.

## Vocabulary

An annotation goes in one of these places:

| Place | What it is |
|---|---|
| type | a class, record, enum or sealed type that exports a type or a shape |
| variant | a direct subtype of a union |
| entity property | a property of an entity |
| value property | a property of a value object that is no wrapper |
| wrapper property | the one property of a value object that wraps a scalar (`wraps`) |
| shape property | a property of a shape |
| projection property | a property of a projection |

These are the annotations. The arguments are listed in the order they are declared, and the last column says what
each annotation writes in the contract.

| Annotation | Arguments | Places | Contract |
|---|---|---|---|
| `Entity` | `aggregateRoot`, `invariant` | type, variant | `kind: entity`, `aggregateRoot`, `invariant` (D2.2, D3.2, D3.3) |
| `ValueObject` | `invariant`, `wraps` | type, variant | `kind: value`, `invariant` (D2.4); with `wraps`, the type of its one property is the wrapped scalar |
| `Enumeration` | `extensible` | type | `kind: enum`, `extensible` (K2.7); the members are the constants of the enum, or its subtypes when the language writes an extensible enum as a sealed type |
| `Union` | `discriminator` | type | `kind: union`, `discriminator`; the variants are its direct subtypes (D2.6, K2.8) |
| `Variant` | `value` | variant | the key of the variant under `variants`; without it, the class name with a lower-case first letter |
| `Projection` | `source` | type | `kind: projection`, `source` (D2.5) |
| `Shape` | `source`, `partial` | type | a shape under `shapes`, `source`, `partial` (D4, D4.5) |
| `Identity` | — | entity property | a property of `identity` (D2.2) |
| `Owned` | — | entity property | `relation: owned` (D2.4, D3.3, D3.9); a value object owns nothing |
| `Reference` | — | entity property, value property | `relation: reference` (D3.9) |
| `Length` | `minLength`, `maxLength` | entity property, value property, shape property | `minLength`, `maxLength` |
| `Range` | `minimum`, `maximum`, `exclusiveMinimum`, `exclusiveMaximum`, `multipleOf` | entity property, value property, shape property | the same keys |
| `Items` | `minItems`, `maxItems`, `uniqueItems` | entity property, value property, shape property | the same keys (D3.8) |
| `Pattern` | `value` | entity property, value property, shape property | `pattern`, an ECMA-262 regular expression (K2.6) |
| `Format` | `value` | entity property, value property, shape property | `format` |
| `Decimal` | `precision`, `scale` | entity property, value property, wrapper property | the type `decimal(p,s)` (K2.12) |
| `Default` | `value`, `phase` | entity property, value property | `default: {value, phase}` (D3.1) |
| `RequiredWhen` | `property`, `members` | entity property, value property | `requiredWhen: {<property>: [<members>]}` (D3.6) |
| `AbsentWhen` | `property`, `members` | entity property, value property | `absentWhen: {<property>: [<members>]}` (D3.6) |
| `MinimumOf` | `value` | entity property, value property | `minimumOf` (D3.7) |
| `MaximumOf` | `value` | entity property, value property | `maximumOf` (D3.7) |
| `Role` | `value`, `provider` | shape property | `role`, `provider` (D4, D4.6) |
| `Source` | `value` | projection property | the source path of the property, such as `destination.city`; without it, its own name (D2.5) |

Two annotations have an enumeration as an argument:

| Enumeration | Constants | Contract |
|---|---|---|
| `Phase` | `decode`, `business`, `storage` | the `phase` of a `default` (D3.1) |
| `RoleKind` | `caller`, `application`, `storage`, `derived` | the `role` of a shape property (D4); `actor` comes with the auth profile |

Two arguments are text. A bound of `Range` is text, such as `"0.5"`, so that whole and decimal numbers both fit. A
`Default` holds its value as JSON text, such as `"3"` or `"\"standard\""`.

## Not in the vocabulary

Some parts of a contract have no annotation:

- The `mappings` of the [mapping profile](../spec/profiles/mapping.md) and the sections of the other profiles. You
  write those in the base contract.
- The keys of later profiles, such as `immutable`, `transitions`, `command` and `strategy`, and the `maxSize` and
  `mediaTypes` of a `binary` (REST, K2.11). They join the vocabulary with their profile, named by the same rules.
