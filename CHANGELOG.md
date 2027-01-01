# Changelog

All notable changes for readers of the specification and for builders of Rialto tooling are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

The first version, built in slices. Slice 0: the whole contract format 1.0.0 with its JSON Schema, the rules every
generator follows, and the test contracts that check a tool against them. What each section means for generated code
comes with the profile of its slice: slice 1 brings domain and mapping,
slice 2 REST and errors.

### Added

**Specification**

- Guides that explain a feature in depth: why it exists, what a tool does in each situation, the edge cases and the
  design decisions. [Validation and diagnostics](docs/guides/validation-and-diagnostics.md),
  [contracts over several files](docs/guides/contracts-over-several-files.md),
  [sources and references](docs/guides/sources-and-references.md),
  [remote sources and the lock](docs/guides/remote-sources.md) and [types](docs/guides/types.md).

- The handbook explains the specification to contract authors, with examples. Its chapters are
  [REST operations](handbook/rest.md) and [mapping](handbook/mapping.md).
- A short explanation of a requirement, with how to solve an error about it: [`explain/`](explain/mapping.yaml), and the
  index [`explain-index.json`](explain/explain-index.json) for tools. The first ones explain enum values (M3.5), the
  types that correspond (M3.13), the parameters of an operation (R1.5) and plain lists (R2.7). Each has a pair of contracts below `examples/requirements/`, one with the error and one
  without.
- M3.5 and M3.13 have parts with a number of their own, such as M3.5b and M3.13f, so that an error names the exact rule.
- The [REST profile](spec/profiles/rest.md) (R): what the operations of a contract mean next to the OpenAPI document, and
  what generated clients and servers keep.
  - Every path and query parameter belongs to a property that `parameters` names, with a type that corresponds
    (R1.5, `RIALTO-P015`). An object as parameter has a mapping from its schema toward the type of the property (R1.5f),
    and a query parameter of `list.wire` is not in `parameters` (R1.5h).
  - `output: list<T>` is a plain list, with a declared maximum and with the schema of `T` as its items (R2.7,
    `RIALTO-P033`).
- The [overview](spec/overview.md), [core](spec/core.md) and the [contract format](spec/contract.md). Core defines the
  terms and the rules every generator follows (C1–C8).
- Every requirement has a stable id, such as `K1.2`, so tools, tests and findings can cite it. Requirements use MUST,
  SHOULD and MAY (BCP 14).
- Every document ends with the rationale for its choices, including the alternatives that were rejected.

**Contract format 1.0.0**

- A JSON Schema for every section: [`spec/contract-1.0.0.schema.json`](spec/contract-1.0.0.schema.json), also served
  at `https://rialto.buijs.dev/spec/contract-1.0.0.schema.json`. Point your editor at it for completion and checks
  while you write a contract.
- Types (K2): every type has exactly one JSON form on the wire. Decimals, date-times, durations, map keys, extensible
  enums, discriminated unions, and `json` and `binary` for free-form and binary data. A time of day is a
  `localTime`, named like `localDateTime`, as it has no offset; the format has no type for a time with one.
- Dates and times are written strictly and read leniently (K2.13): a generator writes one form, and reads each form
  that the standard date and time libraries of common platforms write for a valid value, such as a time without
  seconds that are zero, a zone left out when it is a fixed offset, or a sign before each part of a duration. Only
  values that every platform holds are valid, to the nanosecond: the years 0001..9999, also in UTC, an offset in
  whole minutes within ±14:00, each part of a `period` within ±(2^31 − 1), and a `duration` within ±(2^63 − 1)
  nanoseconds. Another is rejected, never rounded (K2.14). A grammar gives exactly the texts that are read. Code that
  holds a time zone database rejects a zone it does not know, or an offset that does not fit the zone, and never
  corrects it (K2.15). A default of a date or time type in a contract is any text that generated code reads (D3.1). [`examples/types/date-time-values.json`](examples/types/date-time-values.json) has the vectors
  to test against; where a vector differs from the rules, the rules apply.
- Every number in a contract (`maxLength`, `maxItems`, `maxSize`, …) is a 32-bit signed integer, at most 2147483647,
  so every language can hold it.
- Type expressions follow a grammar in the contract format (K2.12), checked by the tool, not by the JSON Schema: an
  invalid one, such as `list<list<int32>>`, `map<boolean, string>`, `decimal(2,3)`, `decimal(39,2)` or `list< string >`,
  is `RIALTO-K006`, and a `binary` in a collection or without `maxSize` `RIALTO-P021`. The only space allowed is the
  optional one after the comma of a map, and a `decimal(p,s)` has at most 38 digits.
- A value fits a `decimal(p,s)` when it can be written with exactly `s` fraction digits, in at most `p` digits, without
  losing one; zeros at the end of the fraction do not count (K2.2).
- A `pattern` is an ECMA-262 regular expression, which the JSON Schema checks (`format: regex`, `RIALTO-K002`).
- A YAML contract uses only what JSON can express (K1.11): keys are strings, no anchors or aliases, and no tags
  beyond the YAML 1.2 core schema; anything else is `RIALTO-K001`.
- A reference to a source the contract does not declare is `RIALTO-K004`, like any other unresolved name.
- `description` in CommonMark on types, properties, shapes, operations, events and error codes (K3).
- Sources (K4): a contract points into OpenAPI, AsyncAPI and SQL documents instead of repeating them. A SQL source can
  be the migrations of a service, applied in version order, and files without a version after them in an
  order that does not depend on where the contract is (K1.9). Remote sources are pinned by hash in the lock of the
  contract, `shipment.rialto.lock` next to `shipment.rialto.yaml`, which names the contract it belongs to, so contracts
  in one directory never share a lock (K4.6, K4.7); a lock that cannot be read or written, or belongs to another
  contract, is an error (`RIALTO-K010`), never an empty lock. A lock with keys of a newer version is read, never written
  (K4.5).
- Contracts over several files (K5): a root lists its fragments under `include`, and they merge by name into one
  bundled document.
- Extension keys `x-<generator>-<name>` for the settings of one generator (K1.8).
- Standard diagnostic codes (K1.10): `RIALTO-K…` for the format, `RIALTO-S…` for sources and `RIALTO-P…` for the rules
  of the profiles. Every tool reports the same code for the same problem. The table lists every code already; the
  `P` rules come with their profiles.

**Domain and mapping (slice 1)**

- The [domain profile](spec/profiles/domain.md) (D1–D4): entities with a logical identity, value objects, enums,
  unions and projections, owned and referenced relations, conditional and relative property rules, and shapes with
  value providers. Its checks are `RIALTO-P001`, `RIALTO-P002`, `RIALTO-P012`, `RIALTO-P014`, `RIALTO-P038`,
  `RIALTO-P046`, `RIALTO-P047`, `RIALTO-P048` and `RIALTO-P049`. A default fits its property all the way down (D3.1):
  property by property, and as a member of its enum, also of an extensible one. The bounds of a shape property admit a
  value together with those of its source property.
- The [mapping profile](spec/profiles/mapping.md) (M1–M5): how a contract type corresponds to an API schema, in
  which direction, with paths, presence flags, conversions, nested values and collections. A tool checks the coverage
  of each mapping (`RIALTO-P025`), its presence flags (`RIALTO-P039`) and its enum members and union variants
  (`RIALTO-P050`): in each direction the entry declares, and between two schemas too.
- A mapping names each property of both sides, under `properties` or in `ignore` (M2.11, `RIALTO-P025`), also a nullable
  one and one of a child that a path goes into. Equal names never make two properties correspond, so an entry always
  says where its value comes from: `id: {source: id}`. A path key covers what the child requires (M2.10).
- A mapping can name every property of an external schema, such as `first-name`, `$type` or one that is really called
  `address.city` (M2.12). In a path, the longest name that the schema declares wins.
- An external schema with `nullable: true` and an `allOf` of exactly one schema, the way OpenAPI 3.0 writes a
  reference that admits null, is the form of a nullable reference (M2.8): the whole admits null. It holds nothing else
  but a `type` and annotations. Such a reference to a union is that union, so its mapping declares `variants`
  (`RIALTO-P050`). A schema with more next to the `allOf`, such as `properties`, is one of its own, such as a variant.
- A property with a projection or a union as its type needs `mapping.nested`, as it maps through a mapping of its own
  (M4.1). A union needs `mapping.union` as well.
- A mapping never turns null into an empty collection or a default (M3.2, M3.4): null toward a non-nullable property
  fails as `validation`, in partial mappings too. If null means something else, a converter says what.
- A tool rejects a mapping from a nullable property to a non-nullable one (M3.12, `RIALTO-P051`), since every call
  that sends null would fail. A converter with `nulls: pass`, or `custom: true`, decides what null becomes instead.
- One table of conversions for every generator (M3.13): values correspond by their JSON form, and a tool rejects a
  pair that does not (`RIALTO-P052`), such as a `decimal` and a `number` with `format: double`, a `date` and a
  `date-time`, or a list and a string. A `localTime` and a `localDateTime` correspond to `format: time-local` and
  `format: date-time-local` of the format registry of OpenAPI, never to `format: time`, which has an offset.
  A generator supports each pair of the table without a converter, also when it
  gives a form a richer class, such as a URI for a `string` with `format: uri` (M3.1); it makes no other pair work
  without one. A contract that is valid is so for every generator.
- An enum corresponds to an enum, a string form or `json` only (M3.13, `RIALTO-P052`), and a schema with `enum` and a
  type other than `string` has the form of that type. Before, an enum corresponded to anything. A schema of type `string`
  with `enum` is an enum whatever its `format`, also as the elements of an array or the values of a map.
- The discriminator of a schema that is a variant of a union schema is a constant, as that of a contract variant is
  (M2.8, M3.10): it needs no entry, also when the contract names its discriminator differently. The document says what is
  a variant (`discriminator.mapping`, `oneOf`, `anyOf` or `allOf`), never an equal name.
- A property of a mapping entry is mapped or ignored, never both (M2.8, `RIALTO-P025`), also when the entry maps only a
  part of it, such as `address.city` next to `ignore: [address]`. With `custom: true`, `presence` or
  `version: stored` the entry maps no value itself, so its property may be ignored.
- The enum rules also hold for the elements of a list or set and the values of a map, which the `members` of the entry
  relate (M3.5, `RIALTO-P050`). The keys of a map are left out.
- `members`, `fallback` and `unknown` on a pair without an enum are an error (M3.5, `RIALTO-P050`), because they would do
  nothing there. A value object with `wraps: string` is an open string, as M3.13 already said of its form.
- A path that goes on through a list or set whose elements can be null can end in null (M3.12, `RIALTO-P051`), also that of
  a projection property.
- A schema that no value fits does not correspond to `json` or to a schema without a type either (M3.13, `RIALTO-P052`). One that admits null only needs
  no mapping of its own, and a schema of an `integer` and one of a `number` admit the integers together (M2.8).
- A reference to an entity whose identity is a value object maps through a mapping of its own with that value object
  (M3.13, M4.1, `RIALTO-P052`).
- Tables of one name in two SQL schemas are two tables, and a reference to that name is ambiguous (K1.9, `RIALTO-S002`).
  A reference still names no SQL schema.
- Each key of a `rest` per source names the source of its reference (K1.2, `RIALTO-K004`).
- A test contract for the children of a stored projection (`RIALTO-S002`).
- The `discriminator` column of a stored union is in the table of the union, with `strategy: joined` too (K1.2,
  `RIALTO-S002`).
- The bounds of an `int32`, `int64` or `decimal(p,s)` leave a value of that type (D3.1, `RIALTO-P047`): `minimum:
  3000000000` on an `int32` does not, nor `exclusiveMinimum: 4` with `exclusiveMaximum: 5`.
- In a YAML source, `type: null` without quotes is the type `null` (M2.8).
- Test contracts for rules that no test contract covered: the view of `after: {navigate: …}` (`RIALTO-K004`), the
  discriminator column of a union in one table (`RIALTO-S002`), a negated POSIX class in a `pattern` (`RIALTO-K002`) and a
  contract over several files of another format version (`RIALTO-K003`).
- On a side of the contract, a `source` or `ignore` path names a property at each step (M2.8, `RIALTO-P025`). Before,
  only its first name was checked.
- A nested value and each pair of union variants need a mapping of their own, in each direction the entry declares
  (M4.1): a tool rejects a value object, entity, projection or union whose schema is inline or a `$ref` to a schema
  that no entry maps with it (`RIALTO-P052`, M3.13), and a pair of variants without a mapping of its own
  (`RIALTO-P050`, M3.10), also a variant without properties. Between two contract types, and between two schemas of
  which one has `properties`, a nested value needs one too. Before, the contract left this to the generator, so one
  could map by equal names and another fail.
- A property with `relation: reference` has the form of the identity of its entity, or of the entity itself
  (M3.13). In the second form the entity maps through a mapping of its own, so a tool rejects an inline schema or a
  `$ref` to a schema that no entry maps with the entity (`RIALTO-P052`). Before, M3.13 named only the identity,
  while the Shipment example sends the entity.
- A schema whose types contradict each other, such as an `allOf` of a `string` and an `integer`, admits no value
  but null (M3.13): it corresponds to any value when it admits null, and to none when it does not
  (`RIALTO-P052`). A declaration that only annotates a property, such as a `description` in an `allOf`, does not
  change which schema its `$ref` points at. Before, tools could decide either case differently.
- A reference to an entity whose identity has more than one property is sent as an object, which maps through a
  mapping of its own with the entity (M3.13, M4.1, `RIALTO-P052`). Before, any object schema passed as such an
  identity, also one without its properties.
- A union variant MUST NOT be a value object with `wraps` (D2.6, `RIALTO-P002`): a variant is an object, which holds
  the discriminator (K2.8).
- The Shipment example and the support documents `api.json`, `starter.json` and `coverage.json` declare
  `format: int32` on the integers that hold an `int32`. An `integer` without a format fits any `int64` (M3.13).
- `jsonschema` sources: a contract can map a type onto a schema in a JSON Schema document of its own (draft-07,
  2019-09 or 2020-12, K1.14, `RIALTO-S008`), such as `label#/$defs/ShippingLabel`; `label#` is the whole document. A `$ref` is followed
  only within the same document (K1.12, `RIALTO-S006`), and each key accepts references into sources of certain kinds
  only (K1.13, `RIALTO-S007`).
- The [Shipment example](examples/shipment/README.md): one application traced through all profiles, with its
  OpenAPI, AsyncAPI and SQL documents, the same contract over several files, and the scenarios that the `Examples:`
  line of each requirement group links to.
- Test contracts for the domain and mapping profiles and for `jsonschema` sources.
- The vocabulary of the [annotations](docs/annotations.md) that a contract is exported from (code-first): one name
  per term of the domain profile, the same in every language, by rules that derive each name from the specification.

**Checking a tool**

- Test contracts in [`examples/contracts`](examples/contracts/README.md): valid contracts that must pass, and invalid
  ones that each name the codes they must produce. They cover documents that are not a mapping, a key that is used
  twice, a file with two documents, schema violations, also in types of different kinds, unsupported versions,
  unresolved references, duplicate names, invalid map keys, missing sources, an unusable lock, a lock of another
  contract and contracts over several files.
- `rialto conformance`, of [rialto-jvm](https://github.com/buijs-dev/rialto-jvm), runs any tool over the test
  contracts and reports per contract whether it passed, so anyone can repeat a claim of conformance.
- The test contracts, the JSON Schema and the Markdown of the specification are published together as
  `dev.buijs.rialto:rialto-spec`, so a tool can test against a fixed version of them.

**Project**

- The site [rialto.buijs.dev](https://rialto.buijs.dev/), built from this repository.
- A [roadmap](https://rialto.buijs.dev/roadmap/) on the site: the slices on the way to 1.0.0 and their status in every
  repository, read from the `roadmap.yaml` of each.
- Licensed under the Apache License 2.0.
