# Mapping profile

Status: Profile of Specification 1.0.0-rc.1. Requirements use the prefix M and follow the [core](../core.md) conventions.

## Purpose

A mapper converts a value of one representation (the source) into a new value of another (the target), following the declared correspondence and conversions. Typical pairs are a transport DTO and a domain type. A mapper does not load relationships, call business logic, authorize or update an existing object in place.

The [handbook](../../handbook/mapping.md) explains this profile to contract authors, with examples. It is informative.

## Example

From [shipment.rialto.yaml](../../examples/shipment/shipment.rialto.yaml), shortened:

```yaml
mappings:
- source: api#/components/schemas/Shipment
  target: Shipment
  direction: both
  properties:
    id: {source: id}
    note: {source: deliveryNote}
    state:
      source: state
      members: {draft: draft, approved: approved, rejected: rejected}
    createdAt:
      source: createdAt
      converter:
        toTarget: parseShipmentInstant
        toSource: formatShipmentInstant
        nulls: pass
        scope: whole
  ignore:
  - legacyReference
```

One entry maps the API's `Shipment` and the contract's `Shipment` in both directions. Each key names a property of the target. `note` comes from `deliveryNote`, and the other way round. `state` declares its members: equal names alone never make two members correspond. `createdAt` passes through two authored converters. `id` has the same name on both sides and still has an entry, because equal names never make two properties correspond. `legacyReference` is ignored.

## Terms

| Term | Meaning |
|---|---|
| Mapping pair | Two representations that a mapping relates, in one or both directions. |
| Target coverage | For each required target property, the rule that supplies its value: a source property, a converter, a custom mapping, or a default valid in its phase. |
| Conversion | A structural change of representation, such as an integer width check, an enum correspondence or wrapper construction. Never a business transition. |
| Guarded conversion | A conversion that checks range or null at execution and can fail, such as int64 → int32. |
| External converter | An authored function that the contract references by name. The mapper calls it but does not own it. |
| Custom mapping | A seam where authored code supplies selected target values. Ignoring a source property supplies nothing. |
| Whole-value and element conversion | Conversion of a collection as a whole, and conversion of each element. Separate policies. |

## Contract

`mappings` is a list. Each entry:

| Key | Required | Meaning |
|---|---|---|
| `source`, `target` | yes | references to two representations: contract types or shapes, or external schemas: schemas in an `openapi`, `asyncapi` or `jsonschema` source, such as `api#/components/schemas/Shipment` |
| `direction` | yes | `toTarget`, `toSource` or `both` |
| `properties` | no | per property of the target, where its value comes from (M2.11): `source`, `converter` and `custom: true` (M2.8), `version: stored` (M2.9) or `presence: <property>` (M3.11). A key MAY be a path into a child (M2.10) |
| `ignore` | no | properties to leave out, of either side |
| `variants` | no | for unions: source discriminator value → target discriminator value |

A key always names a property of the target, and `source` a path on the source side. `direction` only says which way the values go. With `colour: {source: hue}`, a `toTarget` mapping copies `hue` to `colour`, a `toSource` mapping copies `colour` to `hue`, and a `both` mapping does both.

For a property `as: [identity, command]` (L1.7), `source` names the path of each form: `source: {identity: <path>, command: <path>}`.

A converter is declared as `converter: {toTarget: <name>, toSource: <name>, nulls: pass | skip, scope: whole | element}`. Enum members are declared as `members: {<source>: <target>}`, with `fallback: <member>` or `unknown: keep` for other values (M3.5). A set or map can declare `onDuplicate: reject | keepFirst` (default `reject`, M4.5).

Equal names never make two properties correspond. An entry names each property of both sides, under `properties` or in `ignore` (M2.11).

## Capabilities

The baseline is a one-direction mapping of record-like types with scalar properties. M1.2 and M1.3 always apply.

| Identifier | Capability | Prerequisites | Requirements |
|---|---|---|---|
| `mapping.direction.reverse` | the reverse direction of a pair | — | M2.4 |
| `mapping.partial` | partial inputs (absent, null, value) | — | M3.2 |
| `mapping.nested` | nested types: a property, or its elements or values, of a value object with properties, an entity, a projection or a union | — | M4.1, M4.2 |
| `mapping.nested.path` | a property of a nested child or value object mapped from a property of the parent | — | M2.10 |
| `mapping.presence` | a flag that tells whether a property was present in the input | mapping.partial | M3.11 |
| `mapping.collection` | ordered collections | — | M4.3, M4.4 |
| `mapping.collection.set` | sets and maps | mapping.collection | M4.5 |
| `mapping.enum` | enum correspondence | — | M3.5 |
| `mapping.union` | unions, as a side of a mapping or as the type of a property | — | M3.10 |
| `mapping.wrapper` | value-object wrappers | — | M3.6 |
| `mapping.converter.external` | external converters | — | M3.7, M3.8, M3.9 |
| `mapping.custom` | custom mappings | — | M2.5, M2.6 |
| `mapping.configuration.layered` | mapping rules from several configuration layers | — | M1.5 |

## Requirements

### M1. Selection

Examples: test contracts [`invalid/mapping-competing.yaml`](../../examples/contracts/invalid/mapping-competing.yaml), [`invalid/mapping-coverage.yaml`](../../examples/contracts/invalid/mapping-coverage.yaml), [`invalid/mapping-equal-names.yaml`](../../examples/contracts/invalid/mapping-equal-names.yaml), [`invalid/mapping-ignored-part.yaml`](../../examples/contracts/invalid/mapping-ignored-part.yaml), [`invalid/mapping-ignored.yaml`](../../examples/contracts/invalid/mapping-ignored.yaml), [`invalid/mapping-jsonschema-ref.yaml`](../../examples/contracts/invalid/mapping-jsonschema-ref.yaml), [`invalid/mapping-jsonschema-uncovered.yaml`](../../examples/contracts/invalid/mapping-jsonschema-uncovered.yaml), [`invalid/mapping-names.yaml`](../../examples/contracts/invalid/mapping-names.yaml), [`invalid/mapping-path-schema.yaml`](../../examples/contracts/invalid/mapping-path-schema.yaml), [`invalid/mapping-path-uncovered.yaml`](../../examples/contracts/invalid/mapping-path-uncovered.yaml), [`invalid/mapping-path-unnamed.yaml`](../../examples/contracts/invalid/mapping-path-unnamed.yaml), [`invalid/mapping-path.yaml`](../../examples/contracts/invalid/mapping-path.yaml), [`invalid/mapping-presence-sides.yaml`](../../examples/contracts/invalid/mapping-presence-sides.yaml), [`invalid/mapping-source-path.yaml`](../../examples/contracts/invalid/mapping-source-path.yaml), [`invalid/mapping-unnamed-nullable.yaml`](../../examples/contracts/invalid/mapping-unnamed-nullable.yaml), [`invalid/mapping-unnamed-source.yaml`](../../examples/contracts/invalid/mapping-unnamed-source.yaml), [`invalid/mapping-version.yaml`](../../examples/contracts/invalid/mapping-version.yaml), [`valid/starter.yaml`](../../examples/contracts/valid/starter.yaml).

- **M1.1** A mapping MUST name its source, target and direction. Matching names alone MUST NOT create a mapping pair.
- **M1.2** A generator MUST reject, with an actionable diagnostic, an unsupported type, capability or construction mode. It MUST NOT ignore an unknown property path or conflicting rules.
- **M1.3** A generator MUST reject a mapping that needs a capability whose prerequisite it lacks.
- **M1.4** A generator MUST document how target types are constructed, and which checks it performs and which it leaves to the compiler. A check left to the compiler MUST NOT be presented as verified.
- **M1.5** When mapping rules come from several layers, the effective rules MUST follow C5.9 and C5.10. A lower-priority inferred rule MUST NOT override a higher-priority explicit rule.

### M2. Correspondence and coverage

Examples: scenarios S01, S04, S15, S39, S40 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`invalid/mapping-competing.yaml`](../../examples/contracts/invalid/mapping-competing.yaml), [`invalid/mapping-coverage.yaml`](../../examples/contracts/invalid/mapping-coverage.yaml), [`invalid/mapping-equal-names.yaml`](../../examples/contracts/invalid/mapping-equal-names.yaml), [`invalid/mapping-ignored-part.yaml`](../../examples/contracts/invalid/mapping-ignored-part.yaml), [`invalid/mapping-ignored.yaml`](../../examples/contracts/invalid/mapping-ignored.yaml), [`invalid/mapping-jsonschema-ref.yaml`](../../examples/contracts/invalid/mapping-jsonschema-ref.yaml), [`invalid/mapping-jsonschema-uncovered.yaml`](../../examples/contracts/invalid/mapping-jsonschema-uncovered.yaml), [`invalid/mapping-names.yaml`](../../examples/contracts/invalid/mapping-names.yaml), [`invalid/mapping-path-schema.yaml`](../../examples/contracts/invalid/mapping-path-schema.yaml), [`invalid/mapping-path-uncovered.yaml`](../../examples/contracts/invalid/mapping-path-uncovered.yaml), [`invalid/mapping-path-unnamed.yaml`](../../examples/contracts/invalid/mapping-path-unnamed.yaml), [`invalid/mapping-path.yaml`](../../examples/contracts/invalid/mapping-path.yaml), [`invalid/mapping-presence-sides.yaml`](../../examples/contracts/invalid/mapping-presence-sides.yaml), [`invalid/mapping-source-path.yaml`](../../examples/contracts/invalid/mapping-source-path.yaml), [`invalid/mapping-unnamed-nullable.yaml`](../../examples/contracts/invalid/mapping-unnamed-nullable.yaml), [`invalid/mapping-unnamed-source.yaml`](../../examples/contracts/invalid/mapping-unnamed-source.yaml), [`invalid/mapping-version.yaml`](../../examples/contracts/invalid/mapping-version.yaml), [`valid/jsonschema-root.yaml`](../../examples/contracts/valid/jsonschema-root.yaml), [`valid/jsonschema-source.yaml`](../../examples/contracts/valid/jsonschema-source.yaml), [`valid/mapping-paths.yaml`](../../examples/contracts/valid/mapping-paths.yaml), [`valid/starter.yaml`](../../examples/contracts/valid/starter.yaml).

- **M2.1** A generator MUST determine target coverage for every required target property it can inspect, and MUST reject a property without coverage or with competing sources. Coverage left to the compiler MUST be identified as such (M1.4).
- **M2.2** Ignoring a source property MUST NOT count as coverage of a target property.
- **M2.3** A mapped property MUST get its value from the rule resolved for the selected direction, never from an unrelated property with the same name. Renaming MUST NOT change the value.
- **M2.4** Each direction of a mapping MUST resolve its own coverage, converters, ignored properties and custom mappings. A forward mapping MUST NOT imply a reverse, nor an inverse of a lossy conversion.
- **M2.5** A missing custom implementation MUST make generation or compilation fail. Generated code MUST NOT contain a fallback implementation.
- **M2.6** Generated code MUST call the custom mapping and treat its result like any other mapped value.
- **M2.7** Mapping MUST NOT mutate its source, access storage or network, or execute workflow transitions.
- **M2.8** A tool that validates a contract MUST check each mapping entry in each direction it declares, as follows (`RIALTO-P025`). In each direction, the input is the side the values come from and the output the side they go to.
  - Each key under `properties`, or the first name of a path key (M2.10), MUST be a property of the target. There are two exceptions:
    - with `custom: true` in a `toSource` or `both` entry, the key MAY be a property that only the source has;
    - with `version: stored`, the key MUST be a property of the external side, and declares nothing else (M2.9).

    Each `source` MUST start with a property of the source. Each `ignore` MUST name a property of either side, and MUST NOT name one that an entry maps: a property is mapped or ignored, never both. An entry for a path below a property, such as `address.city`, maps that property too, so `address` MUST NOT be ignored next to it. An entry with `custom: true`, `presence` or `version: stored` does not map a value itself, so its property MAY be ignored. When both sides have a property of that name, the path is rejected only when the entries map both. On a side of the contract, a path MUST name a property at each step; in a union, a property of one of its variants.
  - Each required property of the output MUST be covered, by one of:
    - the entry that produces it: toward the target its key or a path under it, toward the source its `source`. A `presence` entry counts only toward the target;
    - `custom: true` or `version: stored` on its name.
  - A property is required when an external schema lists it in `required`, or when a contract entity, value or projection declares it without `nullable` and without `default`. In a mapping of a union variant, the variant's constant covers the discriminator, also that of a schema that is a variant (M3.10); in an entry with `variants`, these cover the discriminator of a schema that is a union. A nested value and a union variant have a mapping of their own, whose entry is checked like any other (M3.10, M3.13); generators check the coverage of shapes and unions (M2.1).
  - Two entries MUST NOT fill the same path of the output, nor one a path inside the other's, such as `loadout` and `loadout.attributes` (C5.2).
  - The properties and `required` of an external schema include those of each schema in its `allOf` and of the schema its `$ref` points at, and so on down. In draft-07, OpenAPI 3.0 and AsyncAPI, keywords next to a `$ref` do not count. In YAML, `type: null` without quotes is the type `null` too. An `anyOf` or `oneOf` of exactly one schema and `{type: null}` is the form of a nullable reference: that one schema applies to a value that is not null, and the whole admits null. So is a schema with `nullable: true` and an `allOf` of exactly one schema, as OpenAPI 3.0 writes a reference that admits null, when it declares nothing else but a `type` and keywords that only annotate (M3.13). Such a reference is the schema it points at, so one to a union is that union, and no variant of it (M3.10). With any other keyword, such as `properties`, it is a schema of its own that builds on the one in its `allOf`. Any other `anyOf` or `oneOf`, and `not`, `if`, `then` and `else`, add nothing. The schemas that apply to a property hold together, in any order: each declaration of it among these schemas, and for each the schemas of its own `allOf` and `$ref`. Its type and its `enum` are what all of them admit, where a `number` admits every `integer`, and it admits null only when one of them says so and none has a `type` without it.
- **M2.9** `version: stored` maps a property of an external schema to the stored version of the entity on the other side (`storage.<type>.version`, P5.6). That side is the entity, or a shape or projection with the entity as `source`. Toward the API the property carries the version. Toward the contract it is read only as the precondition token (R4.5), because the version is not a property of the type. The entity MUST declare `storage.<type>.version` (`RIALTO-P025`).
- **M2.10** A key under `properties` MAY be a path `<p>.<q>`, such as `loadout.attributes: {source: loadoutAttributes}`. The target is a contract type, and `<p>` is one of its properties, also of a projection (M2.8). It is not a collection, and it is an owned child (`relation: owned`) or a value object with properties. `<q>` is a property of its type (`RIALTO-P025`). The key has exactly two names and MUST declare `source` (`RIALTO-P025`). The entries under `<p>` cover it (M2.8). Toward the target, each required property of its type MUST be covered too, by a path key (`RIALTO-P025`). In a shape, the generators check that coverage (M2.1). The entry names the other properties of the type (M2.11).
  - Toward `<p>`: when every input is absent, `<p>` is absent, so a partial update leaves it unchanged (M3.2). When no input holds a value and one is null, a nullable `<p>` is null. Otherwise the mapper builds `<p>` from the entries, or updates it in a partial update.
  - Toward the other side: each entry reads `<q>` of `<p>`. When `<p>` is absent, each entry is absent (M3.2). When `<p>` is null, each entry is null, and fails when its side does not allow null (M3.4).
- **M2.11** A mapping entry MUST name each property of its source and of its target, also one that is nullable or optional. A tool MUST reject an entry that leaves one out (`RIALTO-P025`).
  - Each entry under `properties` MUST declare `source`, `custom: true`, `presence` or `version: stored` (`RIALTO-K002`).
  - A key names the property of the target, and a `source` the property of the source. A key with `custom: true` names the property on each side that has it, and one with `version: stored` the property of the external side. `ignore` names a property on each side that has it.
  - `presence: <property>` does not name `<property>`: the flag does not carry its value.
  - Where a path goes into a property, the entry MUST name each property of the type there too, by a path: with `address.city`, also `address.street`. This holds at each step of a path, for a key and for a `source`, and through a list, set or map. It does not hold when the entry also maps the property as a whole. For a property sent `as: command`, the type is the shape it names.
  - These need no name: the discriminator of a variant (M3.10), the properties of both sides of a union mapping (M3.10), and a property of a shape whose role is not `caller`.
- **M2.12** In `properties`, `source`, `ignore` and `presence`, a property of an external schema is written exactly as the schema declares it, such as `first-name`, `$type` or `Id`. A tool MUST accept every such name.
  - In a path, a `.` separates two names. The name of an external property MAY contain a `.` itself. At each step, a tool MUST take the longest name that the schema declares: when a schema declares `address.city`, that text names this property, and not `city` inside `address`.
  - How a generator turns such a name into an identifier of its language is up to the generator. Two names MUST NOT silently become one identifier (M2.3).

### M3. Presence and conversions

Examples: scenarios S02, S03, S11, S13, S27, S28, S34, S39 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`invalid/mapping-composed.yaml`](../../examples/contracts/invalid/mapping-composed.yaml), [`invalid/mapping-enum-elements.yaml`](../../examples/contracts/invalid/mapping-enum-elements.yaml), [`invalid/mapping-enum-none.yaml`](../../examples/contracts/invalid/mapping-enum-none.yaml), [`invalid/mapping-enum-number.yaml`](../../examples/contracts/invalid/mapping-enum-number.yaml), [`invalid/mapping-enum.yaml`](../../examples/contracts/invalid/mapping-enum.yaml), [`invalid/mapping-identity-value.yaml`](../../examples/contracts/invalid/mapping-identity-value.yaml), [`invalid/mapping-nested.yaml`](../../examples/contracts/invalid/mapping-nested.yaml), [`invalid/mapping-no-value-json.yaml`](../../examples/contracts/invalid/mapping-no-value-json.yaml), [`invalid/mapping-no-value-untyped.yaml`](../../examples/contracts/invalid/mapping-no-value-untyped.yaml), [`invalid/mapping-no-value.yaml`](../../examples/contracts/invalid/mapping-no-value.yaml), [`invalid/mapping-null-elements.yaml`](../../examples/contracts/invalid/mapping-null-elements.yaml), [`invalid/mapping-null.yaml`](../../examples/contracts/invalid/mapping-null.yaml), [`invalid/mapping-nullable-union.yaml`](../../examples/contracts/invalid/mapping-nullable-union.yaml), [`invalid/mapping-presence-sides.yaml`](../../examples/contracts/invalid/mapping-presence-sides.yaml), [`invalid/mapping-presence.yaml`](../../examples/contracts/invalid/mapping-presence.yaml), [`invalid/mapping-reference.yaml`](../../examples/contracts/invalid/mapping-reference.yaml), [`invalid/mapping-types.yaml`](../../examples/contracts/invalid/mapping-types.yaml), [`invalid/mapping-union-reverse.yaml`](../../examples/contracts/invalid/mapping-union-reverse.yaml), [`invalid/mapping-union-schemas.yaml`](../../examples/contracts/invalid/mapping-union-schemas.yaml), [`invalid/mapping-union-variant.yaml`](../../examples/contracts/invalid/mapping-union-variant.yaml), [`invalid/mapping-union.yaml`](../../examples/contracts/invalid/mapping-union.yaml), [`valid/mapping-paths.yaml`](../../examples/contracts/valid/mapping-paths.yaml).

- **M3.1** A generator MUST support every pair that corresponds by M3.13, in each direction the entry declares, with the guards that M3.13 gives, and without a `converter`. It MUST NOT make a pair work that M3.13 rejects, also when its runtime could convert it: such a pair needs a `converter` or `custom: true`. A generator MUST document the representation it gives each form, such as the class of a `string` schema with `format: uri`, and convert between that representation and the other side itself.
- **M3.2** Partial mapping MUST preserve absent, present-null and present-value. Present-null stays null toward a nullable target and fails toward a non-nullable one (M3.4). It MUST NOT become absent, empty or a business default.
- **M3.3** A conversion that is impossible, or loses information, MUST be rejected before execution: a pair that does not correspond by M3.13 (`RIALTO-P052`), and a null that the schemas admit toward a property that does not admit it (M3.12). What remains, such as a malformed string or a number out of range, is guarded at execution (M3.4).
- **M3.4** A guarded conversion MUST fail when the input is malformed, out of range, or null for a non-nullable target, in every mapping, also a partial one. It MUST NOT truncate, wrap around or substitute a default or an empty collection. Toward the contract, a null for a non-nullable target fails as `validation`, with the field error at the property and code `required` (E2.3).
- **M3.5** An enum property mapped without `converter` or `custom` relates members only as its `members` declare. Equal names never make two members correspond. Ordinal position MUST NOT be used. A tool MUST reject an enum mapping that breaks one of the requirements M3.5b to M3.5f (`RIALTO-P050`).
- **M3.5a** These requirements apply to the property where a key or a `source` path ends, also through a path (M2.10).
  - In a list or set, they apply to the elements, and in a map to the values: the `members` of the entry relate those. In a schema, these are its `items` and its `additionalProperties`. They do not apply to the keys of a map.
  - In a mapping of a union variant, the discriminator is no enum property: its value is the constant of the variant, also when the variant declares it (K2.8, M2.8).
  - A side is closed when it is a closed enum or a `string` schema with `enum`. It is open when it is an extensible enum, a contract `string` or a value object with `wraps: string`, or a `string` schema without `enum`. The members of a schema that several schemas apply to (M2.8) are the values that each `enum` among them lists.
- **M3.5b** A closed input MUST list each member in `members`, or cover the rest with `fallback`.
- **M3.5c** An open input MUST declare what other values become: `fallback: <member>`, or `unknown: keep` when the output is open too. `unknown: keep` keeps the value as it is.
- **M3.5d** `members` and `fallback` MUST NOT name a member that a side does not have.
- **M3.5e** `members`, `fallback` and `unknown` relate enum values only, so a tool MUST reject them on a pair of which neither side is an enum or a `string` schema with `enum`, in the property itself, its elements or its map values.
- **M3.5f** In a `both` mapping, `members` MUST be one-to-one, `fallback` applies toward the target only, and a closed source MUST NOT have an open target.
- **M3.6** When an authored value-object invariant rejects a value, the mapping MUST fail instead of producing a value.
- **M3.7** A generator MUST document how an external converter name resolves to a callable, and the accepted callable shapes.
- **M3.8** An external converter MUST resolve to a callable with the declared direction and scope. An incompatible or ambiguous converter MUST be rejected by the generator or the compiler.
- **M3.9** The mapper MUST apply the converter's declared null and scope policy, enforce the target's constraints on its result, and propagate its failure without swallowing or retrying it.
  - `nulls: skip` passes null on as null without calling the converter. `nulls: pass` calls the converter with null too. The default is `skip`.
  - `scope: element` calls the converter for each element of a list or set, and for each value of a map. `scope: whole` calls it once, with the whole value. The default is `element` for a collection and `whole` otherwise.
- **M3.10** A union is mapped variant by variant. The entry declares `variants`, from each discriminator value of the source to one of the target, and each pair of variants has its own mapping. Equal values never correspond by themselves. The rules hold in each direction the entry declares (M2.8). A tool MUST reject a union mapping (`RIALTO-P050`):
  - without `variants`. A mapping is a union mapping when a side is a union of the contract, or when both sides are schemas with a `discriminator.mapping`;
  - whose `variants` leave out a discriminator value of the input: toward the target one of the source, toward the source one of the target;
  - of which `variants` map two values of the source onto one of the target, in a `toSource` or `both` entry;
  - whose `variants` name a value that a side does not have;
  - of which `variants` map a value onto one whose variant has no mapping of its own with the variant of the value, in each direction the entry declares (M4.1), also a variant without properties. The variant of a value of the contract is the type that its `variants` name. The variant of a value of a schema is the schema its `discriminator.mapping` names, or without one the schema with the value as name under `components/schemas`.

  A schema is a variant of a union schema under `components/schemas` when the `discriminator.mapping` of the union names it, the `oneOf` or `anyOf` of the union points at it, or its own `allOf` leads to the union. The discriminator of the variant is then the `propertyName` of the union's `discriminator`, and its constant the value above. An equal name of a schema or a property never makes a variant.
- **M3.11** `presence: <property>` sets a boolean flag from what the input held, such as `scoreSet: {presence: score}`. The flag is true when `<property>` was present in the input, with a value or null, and false when it was absent (C3.1). The entry MUST declare `toTarget` or `both`. The key MUST be a non-nullable `boolean` property of the target, and `<property>` a property of the source. The source MUST keep presence, so it is an external schema or a partial shape (D4.5). The entry declares nothing else. It covers the flag toward the target (M2.8) and produces nothing toward the source (`RIALTO-P039`).

- **M3.12** A tool that validates a contract MUST reject an entry that, in a direction it declares (M2.8), fills a property of the output that does not admit null from a property of the input that does (`RIALTO-P051`). The output then promises a value that the input does not, so the contract is wrong, not the call.
  - The pairs are those of M3.5a: where a key and its `source` path end, also through a path key. A discriminator of a variant is a constant (M3.10), and is no pair.
  - A property of the input admits null when an external schema admits it (M2.8), or when a contract property declares `nullable`, the property itself or one on its path. So does a path that goes on through a list or set whose elements can be null, such as `stops.city` where `stops` is a `list<Stop?>`.
  - A property of the output does not admit null when a contract property declares no `nullable`, also in a partial shape, where it can be absent but not null (M3.2). A property of an external schema does not admit null when the schema does not admit it and lists the property in `required`: an optional one can leave a null out.
  - An entry with `custom: true`, `presence`, `version: stored` or a `source` per form (L1.7) is no pair. Nor is one with a `converter` for the direction that declares `nulls: pass`: the converter decides what null becomes, and its result is checked at execution (M3.9).

- **M3.13** A tool that validates a contract MUST reject an entry that, in a direction it declares (M2.8), maps a pair whose values do not correspond (`RIALTO-P052`). Values correspond by their JSON form: a contract property has the form of its type ([types](../contract.md#types)), a property of an external schema the `type` and `format` that apply to it (M2.8). The requirements M3.13b to M3.13h give the forms that correspond. `json` corresponds to any schema, except as M3.13h states. A scalar never corresponds to an `array` or `object`, nor a collection or named type to a scalar.
- **M3.13a** The pairs, and the entries that are no pair, are those of M3.12. The members of an enum are checked by M3.5 too, and a discriminator of a variant is a constant (M3.10).
- **M3.13b** An enum corresponds to an enum, a string form (a `string`, or a schema of type `string`) or `json`; a schema with `enum` and a type other than `string` has the form of that type. A schema of type `string` with `enum` is an enum, whatever its `format`, also as the elements of an array or the values of a map: its members say which values correspond (M3.5).
- **M3.13c** A list or set corresponds to an `array` whose items correspond to its elements, and a map to an `object` with `additionalProperties` that correspond to its values.
- **M3.13d** A value object, entity, projection or union corresponds to an `object`, or to a schema composed of objects, only through a mapping of its own (M4.1), which checks its properties: the schema of the property, or of its elements or values, MUST be a `$ref` to a schema that an entry maps with the type in each direction the pair goes.
  - The `$ref` may also be the one schema of the form of a nullable reference (M2.8), or the only schema of an `allOf`, as OpenAPI 3.0 writes a reference with `nullable` next to it.
  - A declaration of the property that only annotates it, with nothing but `title`, `description`, `default`, `example`, `examples`, `deprecated`, `readOnly`, `writeOnly`, `$comment`, `externalDocs`, `xml` or `x-` extensions, such as one in an `allOf` that describes a property it inherits, does not count.
  - A shape property sent `as: command` maps so with the shape it names.
  - An inline schema cannot have a mapping of its own (K1.13).
  - Likewise, two different such types of the contract map through a mapping of their own, and so do two schemas of which one has `properties`, also as the elements of two arrays or the values of two maps: each is a `$ref` to a schema that an entry maps with the other.
  - The same type, or the same schema, passes as it is.
- **M3.13e** A property with `relation: reference` has the form of the identity of the entity it names, or of that entity itself, which then maps through a mapping of its own like any entity (M3.13d).
  - A shape property sent `as: identity` has the form of the identity only, one sent `as: command` is an object, and one sent as either has both forms (L1.7).
  - An identity of more than one property is an object, which an entry maps only through a mapping of its own with the entity, as it maps the entity itself (M4.1): a reference to such an entity, also one sent `as: identity`, has the form of the entity. That mapping fills the entity, so the schema holds what the entity requires; to send only the key, a `converter` or `custom: true` maps it.
  - An identity of one property that is a value object without `wraps` maps through a mapping of its own with that value object.
- **M3.13f** A scalar corresponds to the schemas in the table below. A value object with `wraps` has the form of its scalar. Toward the side that holds less, a value that it cannot hold fails at execution (M3.4): out of range, not a whole number, too many digits for a `decimal(p,s)` (K2.2), or text that is not of the form.

  | Contract scalar | Corresponds to a schema of type |
  |---|---|
  | `boolean` | `boolean` |
  | `int32` | `integer`, `number` without `format: float` |
  | `int64` | `integer`, `number` without `format: float` or `double`, `string` where OpenAPI sends it as one |
  | `decimal`, `decimal(p,s)` | `integer`, `number` without `format: float` or `double`, `string` |
  | `float64` | `integer`, `number` without `format: float` |
  | `string` | `string`, with any `format`, also one the table does not name, such as `uri` or `email` |
  | `uuid` | `string` with `format: uuid` or without a format |
  | `date` | `string` with `format: date` or without a format |
  | `localTime` | `string` with `format: time-local` or without a format |
  | `localDateTime` | `string` with `format: date-time-local` or without a format |
  | `instant`, `offsetDateTime` | `string` with `format: date-time` or without a format |
  | `zonedDateTime` | `string` without a format |
  | `duration`, `period` | `string` with `format: duration` or without a format |
  | `bytes` | `string` with `format: byte` or without a format |
  | `binary` | `string` with `format: binary` or without a format |

- **M3.13g** Two contract scalars correspond when they are the same, or `int32` and `int64`. Another pair, such as `instant` and `offsetDateTime`, needs a `converter` (K2.3). Two external schemas correspond when their types are equal, or `integer` and `number`, and two `string` formats when they are equal or one has none: `uri` and `email` do not correspond. A scalar other than `string` corresponds to no `format` but its own: a `uuid` and a `string` with `format: email` do not correspond, because no value is both.
- **M3.13h** A schema whose types admit no value but null, such as `type: 'null'` or an `allOf` of a `string` and an `integer` schema, corresponds to any value when it admits null: only null fits it, which M3.12 checks. Null needs no mapping of its own, whatever type the other side has. When it does not admit null, no value fits it, and it corresponds to none, not even to `json`.

### M4. Nested values and collections

Examples: scenarios S39, S88 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`invalid/mapping-composed.yaml`](../../examples/contracts/invalid/mapping-composed.yaml), [`invalid/mapping-enum-elements.yaml`](../../examples/contracts/invalid/mapping-enum-elements.yaml), [`invalid/mapping-enum-none.yaml`](../../examples/contracts/invalid/mapping-enum-none.yaml), [`invalid/mapping-enum-number.yaml`](../../examples/contracts/invalid/mapping-enum-number.yaml), [`invalid/mapping-enum.yaml`](../../examples/contracts/invalid/mapping-enum.yaml), [`invalid/mapping-identity-value.yaml`](../../examples/contracts/invalid/mapping-identity-value.yaml), [`invalid/mapping-nested.yaml`](../../examples/contracts/invalid/mapping-nested.yaml), [`invalid/mapping-no-value-json.yaml`](../../examples/contracts/invalid/mapping-no-value-json.yaml), [`invalid/mapping-no-value-untyped.yaml`](../../examples/contracts/invalid/mapping-no-value-untyped.yaml), [`invalid/mapping-no-value.yaml`](../../examples/contracts/invalid/mapping-no-value.yaml), [`invalid/mapping-nullable-union.yaml`](../../examples/contracts/invalid/mapping-nullable-union.yaml), [`invalid/mapping-reference.yaml`](../../examples/contracts/invalid/mapping-reference.yaml), [`invalid/mapping-types.yaml`](../../examples/contracts/invalid/mapping-types.yaml), [`invalid/mapping-union-reverse.yaml`](../../examples/contracts/invalid/mapping-union-reverse.yaml), [`invalid/mapping-union-schemas.yaml`](../../examples/contracts/invalid/mapping-union-schemas.yaml), [`invalid/mapping-union-variant.yaml`](../../examples/contracts/invalid/mapping-union-variant.yaml), [`invalid/mapping-union.yaml`](../../examples/contracts/invalid/mapping-union.yaml).

- **M4.1** Nested mapping MUST use the nested mapping for the same direction. An unsupported recursive type MUST be diagnosed instead of generating without bound.
  - A mapping of its own between `X` and `Y`, toward `Y`, is an entry with `X` as `source` and `Y` as `target` that declares `toTarget` or `both`, or one with `Y` as `source` and `X` as `target` that declares `toSource` or `both`. Equal names never stand in for it, so a tool rejects a nested value or a variant without one (M3.10, M3.13): whether two values correspond is a property of the contract, not of the generator.
- **M4.2** Nested mapping MUST preserve presence and null, and report a nested failure with its property path. A cyclic value MUST follow a declared cycle policy or fail.
- **M4.3** Ordered collection mapping MUST preserve order and count. Storage keeps the order of a stored `list<T>` as declared (P4.13): `order` keeps the submitted order, `orderBy` sorts by the data. A null and an empty collection MUST stay distinct: a null toward a non-nullable collection fails (M3.4).
- **M4.4** A failing element MUST be reported with its index or key and MUST NOT be dropped.
- **M4.5** Mapping to a set or map MUST use the declared duplicate policy; without `onDuplicate` it is `reject`. Constructing the target collection MUST NOT collapse duplicates or overwrite keys implicitly.

### M5. Failures and output

Examples: scenarios S62 of the [Shipment example](../../examples/shipment/README.md#6-scenarios).

- **M5.1** A generator MUST document how execution failures are represented, the property path syntax, and which runtime helpers generated code uses.
- **M5.2** A mapping failure MUST identify the mapping, its direction and, where available, the property path, index or key. It MUST NOT require serializing the whole source. A failed construction MUST NOT return a partially populated target.
- **M5.3** When a whole mapper is replaced by authored code, the generator MUST disable the generated registration and preserve authored converters and custom mappings.
- **M5.4** Generated mappers MUST run with only their declared runtime dependencies, without reflection-based discovery or the generator.

## Rationale

- **No null-to-empty, and no implicit list-to-set (M3.4, M4.3, M4.5).** Both lose information: "unknown" becomes "none", and duplicates vanish. A duplicate policy is selected explicitly where it is intended. A null toward a non-nullable property has no policy at all: the property says it is never null, so a null is invalid input. When null and empty mean the same, the property is not nullable on either side; when null means something else, a converter states what.
- **A key names the target, whatever the direction (M2.8).** One entry then serves both directions of a pair. A key that followed the direction would name the other side in a `toSource` mapping, so a `both` mapping would need every pair twice. `source` names a side of the mapping. It does not say where a value comes from.
- **Every property is named (M2.11).** Two teams use the same name for different things, and a tool cannot tell. A written pair is a decision that a reader can review. A property that nobody named is a mistake or a decision that nobody wrote down, so a tool reports it, also when it is nullable. A property that a path key leaves out of a child is lost in the same way.
- **Rejected: a list of properties that are the same on both sides (M2.11).** It is shorter, but gives a pair two places to be declared.
- **Every name of a schema can be written (M2.12).** The API document is often someone else's. When each property must be named, a name that cannot be written would make the whole schema unusable. The longest name wins, so a path means one thing. A wrong reading does not stay hidden: the property that nobody named is reported (M2.11).
- **Reverse is never implied (M2.4).** A forward mapping can be lossy (int64 → int32, ignored properties). An inverse must be declared and checked on its own.
- **Ignore is not coverage (M2.2).** Otherwise, a required target property silently gets a language default.
- **Presence as a flag (M3.11).** A domain command often needs to know whether a field was sent, also when it was sent as null. A flag in the mapping states that once, instead of in every handler.
- **Paths into a child (M2.10).** A flat wire object that becomes a nested child is a structural change. A converter for it hides the mapping from coverage and from the reverse direction.
- **Converters are referenced by name (M3.7).** The contract stays language-neutral. Each generator resolves the name to a function.
- **Fail rather than truncate (M3.4).** A silently wrapped integer is a data corruption bug that surfaces far from its cause.
- **`format: time-local` for a `localTime`, never `format: time` (M3.13).** JSON Schema has no format for a time or a date and time without an offset. The [format registry of OpenAPI](https://spec.openapis.org/registry/format) has them as `time-local` and `date-time-local`: RFC 3339 without the offset, the values of a `localTime` and a `localDateTime`. A client that reads only the OpenAPI document then knows the form too. `format: time` is RFC 3339 `full-time`, which always has an offset, so no text is both a `localTime` and a `format: time`. A time with an offset and without a date names no point in time, because daylight saving time changes the offset of a zone. The contract format has no type for it: such a value is a `string`. A `duration` and a `period` do correspond to `format: duration`, the duration of RFC 3339 Appendix A: most values are both. That grammar has no sign, no fraction of a second and no weeks next to other parts, so a negative value, and a `duration` with a fraction of a second, fail at execution toward it (M3.4).
- **One table of conversions (M3.1, M3.13).** Whether two values correspond is a property of the contract, not of the generator. Otherwise a contract is valid for one generator and fails in another, and the same pair converts in one language and not in the other. The table is written in JSON forms, so a generator that gives a form a richer class, such as a URI for a `string` with `format: uri`, converts it itself. What loses information, such as a `decimal` through binary floating point (K2.1), is not in the table and needs a converter.
- **A nested union needs `mapping.nested` too (M3.10, M4.1).** A property with a union as its type maps through the mapping of that union, like any other nested value. A generator that maps unions only as a side of a mapping cannot generate it, so it has to be able to reject the contract up front (M1.2).
- **A nullable reference holds nothing of its own (M2.8).** OpenAPI 3.0 writes both a reference that admits null and a variant that inherits from its union with an `allOf` of one schema. Only what stands next to it tells them apart. A variant adds something, such as `properties`. Without this rule, a nullable variant would be read as the union itself.
- **Null is a matter of the contract (M3.12).** When a schema admits null where the other side has no room for it, every call that sends null fails. That is a mistake in the contract, so a tool finds it before anything runs, and the guard at execution (M3.4) stays for what no schema describes.
