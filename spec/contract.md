# Contract format

Status: Contract format 1.0.0, part of Specification 1.0.0-rc.1. The format is final when the specification reaches 1.0.0.

A Rialto contract is one document, in YAML or JSON, that describes an application for all profiles. It can be split over [several files](#contract-over-several-files). This document defines the envelope, the type system and references. Each profile defines its own section. The structure is formalized in the JSON Schema [contract-1.0.0.schema.json](contract-1.0.0.schema.json). Requirements use the prefix K.

## Example

Abridged from `shipment.rialto.yaml`, the Shipment example:

```yaml
rialto: "1.0.0"
info: {name: shipment, version: 2.0.0}
sources:
  api: {kind: openapi, path: openapi.json, version: 2.0.0, status: current}
  db: {kind: sql, path: schema.sql, dialect: postgresql}
types:
  ShipmentId: {kind: value, wraps: uuid}
  Shipment:
    kind: entity
    identity: [id]
    properties:
      id: {type: ShipmentId}
      note: {type: string, nullable: true, maxLength: 280}
mappings:
  - source: api#/components/schemas/Shipment
    target: Shipment
    direction: both
    properties:
      id: {source: id}
      note: {source: note}
storage:
  Shipment: {table: db#shipment, columns: {id: public_id, note: delivery_note}}
```

## Document

YAML and JSON represent the same data model. A YAML contract uses only what JSON can express: string keys, no anchors or aliases, and no tags beyond those of the YAML 1.2 core schema (K1.11).

| Key | Required | Content | Defined in |
|---|---|---|---|
| `rialto` | yes | contract format version, a string such as `"1.0.0"` | this document |
| `info` | yes | `name` and `version` (SemVer) of this contract | this document, versioning |
| `sources` | no | external documents the contract refers to | this document |
| `include` | no | the fragments of a contract over several files | this document |
| `types` | no | entities, value objects, enums and projections | domain |
| `shapes` | no | derived input and output shapes | domain |
| `operations` | no | operations and their REST counterparts; list operations | REST, query |
| `errors` | no | error format, categories and application codes | errors |
| `events`, `subscriptions`, `streams` | no | domain events, their channels, consumers, and streams to browsers and apps | events |
| `auth` | no | providers, clients, claims and scopes | auth |
| `mappings` | no | correspondence between representations | mapping |
| `storage` | no | correspondence with tables and columns | persistence |
| `views` | no | screens, fields, actions and slots | presentation |
| `navigation` | no | the menu of the application | presentation |

Keys starting with `x-` are extensions. An extension for one generator is named after it, `x-<generator>-<name>`, such as `x-acme-csv`. Any other unknown key is an error (C5.8).

Where a profile offers several strategies for a concern, such as pagination, the contract selects one explicitly. There are no implicit defaults (see [design rules](overview.md#open-through-strategies), C8.3).

## Sources and references

`sources` maps a short name to an external document. Each source has a `kind` (`openapi`, `asyncapi`, `jsonschema` or `sql`) and a `path`, relative to the contract or an `https` URL. API and schema sources (`openapi`, `asyncapi` and `jsonschema`) also have a `version` and `status`, and `sql` sources a `dialect`. A contract can list several versions of an API (see versioning).

A `jsonschema` source is a JSON Schema document on its own, in JSON or YAML, such as a schema another team shares without an API around it. Its dialect is draft-07, 2019-09 or 2020-12 (K1.14). Without `$schema` it is 2020-12, as in OpenAPI 3.1.

An SQL source can also be a service's migrations. Its `path` then contains `*` or `**`, as in [`include`](#contract-over-several-files), such as `db/migration/*.sql`. The schema is the result of applying the matched files in version order. The version is the number between a leading `V` and `__`, compared part by part: `V1.10__` comes after `V1.9__`. Files without a version follow. They, and files of the same version, are in code point order of their path. That path is relative to the directory before the first segment with `*` and written with `/`, so the order does not depend on where the contract is.

A reference has the form `<source>#<location>`:

| Kind | Location | Example |
|---|---|---|
| `openapi`, `asyncapi`, `jsonschema` | JSON Pointer ([RFC 6901](https://www.rfc-editor.org/rfc/rfc6901)) | `api#/components/schemas/Shipment`, `label#/$defs/ShippingLabel` |
| `sql` | `table` or `table.column` | `db#shipment`, `db#shipment.version` |

A reference with nothing after the `#`, such as `label#`, points at the whole document. An SQL source has no such reference. A `$ref` inside a source is only followed as `#/…` within the same file (K1.12). Each key accepts references into certain kinds of source only, such as an `sql` source for a storage table (K1.13). The guide [sources and references](../docs/guides/sources-and-references.md) explains each rule with examples.

Names without `#` refer to elements of the contract itself: a type, shape, operation or view name, or a property path such as `destination.street`.

**Remote sources.** A source at an `https` URL, such as the OpenAPI document another team publishes, is pinned in the lock of the contract. The lock holds the SHA-256 of each URL's content, in lowercase hexadecimal. It is the file next to the root, named after it: `shipment.rialto.lock` for `shipment.rialto.yaml`. It names the root it belongs to, so contracts in one directory each have their own lock. The lock is committed with the contract, so every build reads the same document until someone updates it on purpose.

```yaml
# shipment.rialto.lock
contract: shipment.rialto.yaml
sources:
  "https://api.example.com/shipments/openapi.json": "3f2a…9c1e"
```

## Contract over several files

A contract can be written as a root and fragments. The root holds `rialto`, `info` and `sources`, and lists its fragments under `include`. A fragment holds `rialto` and any of the sections, never `info`, `sources` or `include`.

```yaml
# shipment.rialto.yaml, the root
rialto: "1.0.0"
info: {name: shipment, version: 2.0.0}
sources:
  api: {kind: openapi, path: openapi.json, version: 2.0.0, status: current}
include: [contract/*.rialto.yaml]
```

```yaml
# contract/shipment.rialto.yaml, a fragment
rialto: "1.0.0"
types:
  Shipment: {kind: entity, identity: [id], properties: {id: {type: ShipmentId}}}
storage:
  Shipment: {table: db#shipment, columns: {id: public_id}}
```

`include` lists paths relative to the root. In a path, `*` matches any characters within one segment and `**` any number of segments. The matched files are read in code point order of their path. A file matched twice is read once. The sections merge as follows:

| Section | Merge |
|---|---|
| `types`, `shapes`, `operations`, `events`, `subscriptions`, `streams`, `storage`, `views` | per name; a name is declared in one file only |
| `mappings` | concatenated: the root first, then the fragments in reading order |
| `errors`, `auth`, `navigation`, extension keys at the top level | in one file only |

Names and references work across files: a fragment may refer to a type of another fragment, and every `source#location` resolves against the `sources` of the root.

The merged contract, without `include`, is the **bundled form**. It is the exchange format: what is published, compared between versions and read by generators of other languages. It is valid against the contract schema. A fragment is valid against `$defs/fragment`.

## Types

Every type has one JSON representation, the form a generator writes, used wherever a value crosses a process boundary (HTTP bodies, query values, cursors in readable form). An OpenAPI document may only narrow it, for example by sending an `int64` as a string.

**Scalars**

| Type | Values | JSON representation |
|---|---|---|
| `boolean` | true, false | `true`, `false` |
| `int32`, `int64` | signed integers of that width | number; an `int64` may be a string where OpenAPI says so |
| `decimal`, `decimal(p,s)` | exact decimal number, optionally with at most `p` digits of which `s` after the point | number or string, as OpenAPI says |
| `float64` | IEEE 754 binary64, without NaN and infinities | number |
| `string` | Unicode text | string |
| `uuid` | UUID ([RFC 9562](https://www.rfc-editor.org/rfc/rfc9562)) | string, lowercase on output |
| `date` | calendar date | `full-date` ([RFC 3339](https://www.rfc-editor.org/rfc/rfc3339)): `2026-10-31` |
| `localTime` | local time of day, to the nanosecond | `partial-time` (RFC 3339): `09:30:00`, `09:30:00.25` |
| `localDateTime` | date and time without offset or zone, to the nanosecond | `full-date "T" partial-time` (ISO 8601): `2026-10-31T09:30:00` |
| `instant` | point in time, to the nanosecond | `date-time` (RFC 3339) in UTC with `Z`: `2026-10-31T08:30:00Z` |
| `offsetDateTime` | point in time with its UTC offset | `date-time` (RFC 3339), offset kept, `Z` for UTC: `2026-10-31T09:30:00+01:00` |
| `zonedDateTime` | point in time in a time zone | `date-time` (RFC 3339) with the zone in brackets ([RFC 9557](https://www.rfc-editor.org/rfc/rfc9557)): `2026-10-31T09:30:00+01:00[Europe/Amsterdam]` |
| `duration` | exact amount of time, to the nanosecond | ISO 8601 duration with days, hours, minutes and seconds only, a day being 86 400 s: `P1DT2H30M`, `-PT1M30S` |
| `period` | calendar amount | ISO 8601 duration with years, months and days only: `P1Y2M10D`, `-P1M` |
| `bytes` | binary data | base64 ([RFC 4648](https://www.rfc-editor.org/rfc/rfc4648) §4) |
| `json` | any JSON value, not interpreted | the value itself ([RFC 8259](https://www.rfc-editor.org/rfc/rfc8259)) |
| `binary` | a stream of bytes with a media type, such as a photo or a PDF | none: a whole request or response body, or a part of `multipart/form-data` (REST, R7) |

For dates and times, a generator also reads the other forms of
[dates and times on the wire](#dates-and-times-on-the-wire): those that the standard date and time libraries of
common platforms write for the same values (K2.13).

**Type expressions.** The `type` of a property is a scalar, a named type, or a collection of one of these (K2.12):

| Form | Example | Meaning |
|---|---|---|
| scalar | `string`, `decimal(10,2)` | a type from the table above |
| named type | `Shipment` | a type declared under `types` |
| `list<T>` | `list<Line>` | ordered elements; in storage, by a declared order (P4.13) |
| `set<T>` | `set<string>` | unique elements |
| `map<K, V>` | `map<Colour, int32>` | values by key |
| `T?` in a collection | `list<string?>`, `map<string, int32?>` | the elements or values may be null |

- A collection holds scalars or named types, not other collections.
- A map key is `string`, `uuid`, `int32`, `int64`, `date` or an enum, also an extensible one. A value object is never a key, also not a wrapper. In JSON a key is written as its string form.
- A `?` belongs after a type argument only. A property that may be null declares `nullable: true` instead.
- `decimal(p,s)` has `p` digits in total (1 to 38), of which `s` after the point (0 to `p`). Both are written without leading zeros. `decimal(10,0)` is a whole number of up to 10 digits. There is no `decimal(p)`. A plain `decimal` has no limit.
- A `binary` is never an element of a collection or a map value, as K2.11 states.
- No spaces, except one after the comma of a map, which is optional: `map<Colour,int32>` is the same type.

Formally, where `scalar` is a name from the table above and `name` a name under `types`:

```text
type       = scalar | name | collection
scalar     = simple | decimal
simple     = "boolean" | "int32" | "int64" | "float64" | "string" | "uuid" | "date"
           | "localTime" | "localDateTime" | "instant" | "offsetDateTime" | "zonedDateTime" | "duration"
           | "period" | "bytes" | "json" | "binary"
decimal    = "decimal" [ "(" digits "," digits ")" ]
digits     = "0" | nonzero { digit }
collection = "list<" element ">" | "set<" element ">" | "map<" key "," [ " " ] element ">"
element    = ( scalar | name ) [ "?" ]
key        = "string" | "uuid" | "int32" | "int64" | "date" | name
```

The rules above say which `name` can be a key and how large `p` and `s` may be.

**Named types** are declared under `types` with a `kind`: `entity`, `value`, `enum`, `union` or `projection` (see domain). An enum with `extensible: true` accepts members that were added later. A union is one of several declared variants:

```yaml
types:
  PaymentMethod: {kind: enum, members: [card, invoice], extensible: true}
  Payment:
    kind: union
    discriminator: method
    variants: {card: CardPayment, invoice: InvoicePayment}
```

**Properties** are declared per type:

| Key | Meaning |
|---|---|
| `type` | scalar, collection or named type |
| `nullable` | null is an allowed value (default false) |
| `minLength`, `maxLength`, `minimum`, `maximum`, `exclusiveMinimum`, `exclusiveMaximum`, `multipleOf`, `minItems`, `maxItems`, `uniqueItems`, `pattern`, `format` | constraints, with the semantics of JSON Schema validation ([2020-12](https://json-schema.org/draft/2020-12/json-schema-validation)). `pattern` is an ECMA-262 regular expression, which the JSON Schema checks (`RIALTO-K002`), and `format` one of the formats defined there, such as `email` and `uri` |
| `maxSize`, `mediaTypes` | for a `binary`: the largest size in bytes (required), and the media types it may have, such as `application/pdf` or `image/*` (default any) |
| `relation` | for a property of an entity or a union of entities, or of their collection: `owned` or `reference`. `reference` is also allowed on the identity type of one entity (domain, D3.9) |
| `requiredWhen`, `absentWhen`, `minimumOf`, `maximumOf` | rules on another property of the same type (domain, D3.6, D3.7) |
| `immutable` | true when the value is set at creation and never changes afterwards (L1.6) |
| `description` | what the property means, in CommonMark |

Nullability belongs to the type. Presence, absent or supplied, belongs to a shape or operation. They are declared separately (C3.1).

**Descriptions.** Types, properties, shapes, operations, events and error codes can carry a `description` in CommonMark, as in OpenAPI and AsyncAPI. A description documents; it never changes generated behavior.

```yaml
Shipment:
  kind: entity
  description: A shipment from a warehouse to a destination.
  properties:
    note: {type: string, nullable: true, description: Free note for the driver.}
```

### Dates and times on the wire

A generator writes strictly and reads leniently, and never accepts a value that is not valid (K2.13, K2.14).

**Written form.** A `date` is `YYYY-MM-DD`, its only form. For `localTime`, `localDateTime`, `instant`,
`offsetDateTime` and `zonedDateTime`:

- the seconds always, and a fraction only when it is not zero, without trailing zeros: `09:30:00`, `09:30:00.12`;
- `T` and `Z` in upper case;
- an offset as `Z` for UTC, else `±HH:MM`;
- the zone of a `zonedDateTime` always in brackets, also when the zone is a fixed offset, which is then written as
  `±HH:MM`: `…+01:00[+01:00]`, `…Z[+00:00]`;
- a zone name as it was read, in the same case.

For `duration` and `period`: only the parts that are not zero, `PT0S` and `P0D` for zero, and a negative amount with
one `-` in front (`-PT1M30S`). A `duration` has hours below 24, and minutes and seconds below 60, a day being
86 400 s: `P1DT2H`. The `T` comes only before a part of the time: `P1D`, not `P1DT0S`. Its seconds have a
fraction only when it is not zero, without trailing zeros: `PT0.5S`. A `period` keeps its parts as they are, without
weeks.

**Also read.** A generator reads the written form and these, and rejects any other text:

- the seconds left out when they are zero: `09:30`, `2026-10-31T09:30+01:00`;
- a fraction of one to nine digits, also with trailing zeros: `09:30:00.120`;
- `T` and `Z` in lower case;
- `+00:00` and `-00:00` for UTC;
- an `instant` with any offset: it is the point in time the offset names;
- for a `zonedDateTime`:
  - no zone, when the zone is a fixed offset: the zone is then the offset;
  - a zone that is a name of the IANA time zone database, or an offset `±HH:MM`;
  - `UTC`, `GMT` or `UT` directly followed by an offset, such as `UTC+01:00`: the zone is that offset;
  - a critical flag `!` before the zone;
  - after the zone, and only after one, any number of the suffix tags of RFC 9557, a key more than once too:
    `u-ca=iso8601`, in lower case and with a critical flag or not, and an elective tag of another key are ignored; a
    tag for another calendar, and a critical tag of another key, are rejected;
- for a `duration`:
  - a `-` in front of each part instead of the whole, the same for every part: `PT-1M-30S`;
  - parts that are zero: `PT0H30M`, and `P0D` for zero;
  - hours of 24 or more, and minutes or seconds of 60 or more: `PT26H` is `P1DT2H`;
  - a fraction of the seconds of one to nine digits, also with trailing zeros: `PT1.500S`;
- for a `period`:
  - a `-` in front of each part instead of the whole, the same for every part;
  - parts that are zero: `P1Y0M` is `P1Y`;
  - weeks, each seven days: `P2W` is `P14D`.

**Formally**, a generator reads these texts and no others, where the lists above say what each means and the rules
below the grammar give the counts and the values:

```text
date           = year "-" month "-" day
localTime      = hour ":" minute [ ":" second [ "." fraction ] ]
localDateTime  = date t localTime
instant        = date t localTime offset
offsetDateTime = date t localTime offset
zonedDateTime  = date t localTime offset [ zone { tag } ]
year           = digit digit digit digit
month          = digit digit
day            = digit digit
hour           = digit digit
minute         = digit digit
second         = digit digit
fraction       = digit { digit }
t              = "T" | "t"
offset         = "Z" | "z" | numoffset
numoffset      = ( "+" | "-" ) hour ":" minute
zone           = "[" [ "!" ] ( zonename | numoffset | prefix numoffset ) "]"
prefix         = "UTC" | "GMT" | "UT"
zonename       = zonepart { "/" zonepart }
zonepart       = zonestart { zonestart | digit | "-" | "+" }
zonestart      = letter | "." | "_"
tag            = "[" [ "!" ] key "=" value { "-" value } "]"
key            = ( lower | "_" ) { lower | "_" | digit | "-" }
value          = ( letter | digit ) { letter | digit }
duration       = [ "-" ] "P" ( days [ "T" clock ] | "T" clock )
clock          = hours [ minutes ] [ seconds ] | minutes [ seconds ] | seconds
days           = [ "-" ] number "D"
hours          = [ "-" ] number "H"
minutes        = [ "-" ] number "M"
seconds        = [ "-" ] number [ "." fraction ] "S"
period         = [ "-" ] "P" ( years [ months ] [ weeks ] [ pdays ] | months [ weeks ] [ pdays ]
               | weeks [ pdays ] | pdays )
years          = [ "-" ] number "Y"
months         = [ "-" ] number "M"
weeks          = [ "-" ] number "W"
pdays          = [ "-" ] number "D"
number         = digit { digit }
digit          = "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9"
letter         = lower | "A" | … | "Z"
lower          = "a" | … | "z"
```

- Every character is ASCII: a digit is `0`–`9` only, and no text has spaces before, after or inside it.
- A `fraction` has one to nine digits. A `number` may have leading zeros: `PT01H` is `PT1H`.
- A `zonepart` is never `.` or `..`, as RFC 9557 has it. It has no limit of length: the time zone database decides
  which names exist (K2.15). A `prefix` is in upper case.
- The parts of a `duration` or a `period` have a `-` all or none, a part that is zero too: `PT0H-30M` is no
  duration. They have none when the whole has one: `-PT-1S` is no duration. A `-` before zero is zero: `-PT0S` and
  `PT-0S` are `PT0S`.
- In a `duration` and a `period`, `P`, `T` and the designators are in upper case, and nothing is in front but a
  `-`: `P1Dt2H`, `pt1s` and `+PT1S` are rejected.

**Values.** A date is one of the proleptic Gregorian calendar, in the years 0001..9999. For an `instant`, an
`offsetDateTime` and a `zonedDateTime`, both the date as written and the date in UTC are within those years:
`0001-01-01T00:30:00+01:00` is no value. An hour is within 00..23, and a minute and a second within 00..59, in a time
and in an offset: `24:00` and a second 60 are no values. A fraction of a second has at most nine digits.
An offset is a whole number of minutes within ±14:00: `+00:19:32` and `+14:30` are no values. A zone that is a fixed
offset is the offset of the value: `…+01:00[+02:00]` is no value. A zone name is kept as it is written, so
`Europe/Amsterdam` and `europe/amsterdam` are different values. Code that holds the time zone database checks the
name and the offset (K2.15). The parts of a `period` all have one sign: `P1Y-2M` is no value. Each part of a
`period` is within ±2 147 483 647, 2^31 − 1, the weeks and the days together counted as days: `P306783379W` is no
value. A `duration` is within ±9 223 372 036.854775807 seconds, 2^63 − 1 nanoseconds, or some 292 years:
`P106751DT23H47M16.854775807S` is the longest (K2.14).

The vectors in [`examples/types/date-time-values.json`](../examples/types/date-time-values.json) give, per type, texts
that a generator reads, the form it writes for each, and texts it rejects. They are examples of the rules above: where
a vector differs from them, the rules apply and the vector is wrong.

## Standard diagnostic codes

Every contract validator and generator reports contract validation errors with these diagnostic identifiers (C5.11, K1.10). The letter after `RIALTO-` is the area of the check: `K` the contract itself, `S` its sources, `P` the rules of a profile. It is not a requirement prefix; the last column names the requirements. A tool may define further codes for its own checks, such as generation or export. They use other letters, and the tool documents them (C5.11).

| Code | Meaning | Requirements |
|---|---|---|
| `RIALTO-K001` | Document is not valid YAML or JSON, is not a mapping, or uses YAML that JSON cannot express (a key that is not a string, an anchor or alias, a tag beyond the core schema) | K1.7, K1.11 |
| `RIALTO-K002` | Contract or fragment violates the JSON Schema (such as an unknown key or wrong value type) | C5.8, K1.7, K5.6 |
| `RIALTO-K003` | Unsupported `rialto` version, or a fragment whose `rialto` version differs from the root's | C5.7, K1.1, K5.3 |
| `RIALTO-K004` | Unresolved reference to a contract element (type, shape, operation, event or view), or a `<source>#<location>` whose source the contract does not declare, or that a `rest` per source has under the name of another source | K1.2 |
| `RIALTO-K005` | Duplicate name within `types` and `shapes`, within a section, or across fragments | K1.3, K5.4 |
| `RIALTO-K006` | Invalid type expression or `wraps` scalar, such as an unknown scalar, a nested collection, `?` outside a collection, a map key that is not an allowed scalar or enum, or a `decimal` whose precision or scale is missing, out of range or written with a leading zero | K2.12 |
| `RIALTO-K007` | An `include` path matches no file | K5.2 |
| `RIALTO-K008` | A fragment declares `info`, `sources` or `include` | K5.2 |
| `RIALTO-K009` | A single-file section (`errors`, `auth`, `navigation`) or top-level extension key appears in two files | K5.4 |
| `RIALTO-K010` | The lock of the contract cannot be read, belongs to another contract, or cannot be written when it must change | K4.5, K4.7 |
| `RIALTO-S001` | A declared source file cannot be read or parsed, or an SQL migration path matches no file | K1.2, K1.9, K4.3 |
| `RIALTO-S002` | An external reference (`<source>#<location>`) does not resolve, or names a table that is in more than one SQL schema | K1.2, K1.9 |
| `RIALTO-S003` | A remote source can neither be fetched nor found in the cache | K4.3 |
| `RIALTO-S004` | A remote source differs from its hash in the lock of the contract | K4.2 |
| `RIALTO-S005` | A remote source does not use `https` | K4.4 |
| `RIALTO-S006` | A schema that a reference reaches has a `$ref` that is not a JSON Pointer within the document, a `$dynamicRef` or `$recursiveRef`, or a `$id` below the root | K1.12 |
| `RIALTO-S007` | A reference points into a source of a kind its key does not accept, or a mapping side does not point at a schema | K1.13 |
| `RIALTO-S008` | A `jsonschema` source names a `$schema` that is not a supported dialect | K1.14 |
| `RIALTO-P001` | An entity identity property does not exist on the entity, or leads back to the entity itself | D2.2 |
| `RIALTO-P002` | Union variants mix entities and value objects, a variant is a union or a value object with `wraps`, or entity variants do not share one identity type | D2.6 |
| `RIALTO-P003` | Query field is not a supported scalar, enum or wrapper (or is `json`), or operator does not apply to the field's type | K2.10, Q1.1, Q1.2 |
| `RIALTO-P004` | List `tiebreaker` is not a sortable, unique, non-nullable query field | Q1.3 |
| `RIALTO-P005` | Operation lists an undeclared error code (an application code that reuses a standard code name violates the JSON Schema, `RIALTO-K002`) | E1.1 |
| `RIALTO-P006` | Invalid property representation in a command shape (`as: identity`, `as: command` or `as: value`), or a read-only to-many reference in a command | L1.2, P4.12 |
| `RIALTO-P007` | The `version` of an OpenAPI or AsyncAPI source does not equal `info.version` of the document | V1.4 |
| `RIALTO-P008` | A scope used in an OpenAPI security requirement of a referenced operation is not declared under `auth.scopes` | S1.1 |
| `RIALTO-P009` | A `list.wire` parameter or response pointer does not resolve in the OpenAPI operation, or has an incompatible type | Q1.4 |
| `RIALTO-P010` | An `errors.wire` pointer does not resolve in the operation's error response schema, or a declared status is missing | E1.2, E1.3 |
| `RIALTO-P011` | An event `subject` does not resolve in its `data` type, an event `type` is not unique, or `channel` or `deadLetter` does not resolve in the AsyncAPI source | A1.1, A1.2 |
| `RIALTO-P012` | A union variant declares the discriminator property with a type other than `string`, or one type is the variant of two values | K2.8 |
| `RIALTO-P013` | A REST list operation omits `wire` or filter and sort encodings, a local list operation declares `wire`, or a `fixed` sort declares a sort parameter or encoding | Q1.6, Q3.1 |
| `RIALTO-P014` | A shape property constraint weakens a bound of the source property (`minLength`, `maxLength`, `minimum`, `maximum` and their exclusive forms, `minItems`, `maxItems`, or a `multipleOf` that is not a multiple of the source's) or does not apply to the property's type (`uniqueItems` applies to `list<T>` only) | C5.4, D3.5, D3.8 |
| `RIALTO-P015` | A REST operation parameter is not mapped in `parameters`, a mapped parameter or property path does not resolve, a path through a list does not give the identity of its element, the types of the two do not correspond, or `parameters` names a parameter of `list.wire` | R1.5, R1.5b, R1.5c, R1.5d, R1.5e, R1.5f, R1.5h |
| `RIALTO-P016` | With `identify: type`, `codeTypes` does not contain exactly one `{code}`, or two codes, or a code and a category, have the same `type` URI | E2.2 |
| `RIALTO-P017` | A deprecated operation is not marked `deprecated: true` in its OpenAPI operation | V2.2 |
| `RIALTO-P018` | With `locationFormat: path`, a top-level property of a request body has the name of a parameter or header of the same operation | E1.5 |
| `RIALTO-P019` | A count operation does not declare the filter parameter of the list it counts, or requires a parameter the list operation does not have | Q5.2 |
| `RIALTO-P020` | A `conditional` operation is not a GET or HEAD, or its OpenAPI operation lacks the `If-None-Match` header, an `ETag` on its success response or a 304 response | R6.1 |
| `RIALTO-P021` | A `binary` property has no `maxSize`, is an element of a collection or a map value, is a query field, or is in a type or shape an operation carries as JSON | K2.11, R7.1 |
| `RIALTO-P022` | An OpenAPI `apiKey` scheme in the security of a referenced operation is not declared under `auth.apiKeys`, or is not sent in a header | S6.1 |
| `RIALTO-P023` | A transition's state property is not a closed enum whose default is a member, a `from` (of a rule or a delete) or `to` is not a member, `transition` (or a rule of its `select`) names an unknown rule, or a command shape contains the state property | L5.1, L5.9 |
| `RIALTO-P024` | `idempotency` is declared on an operation with a safe method (GET, HEAD, OPTIONS), or its header is not a header parameter of the referenced OpenAPI operation | L3.2 |
| `RIALTO-P025` | A mapping entry has a key that is not a property of its target (other than a `custom: true` key on its source, or a `version: stored` key on the external side), a `source` that does not start with a property of its source, or an `ignore` that neither side has or that an entry maps, or either with a path that does not resolve on a side of the contract, or leaves a required property of the side it produces without coverage, also one of a child that a path key builds, or leaves a property of either side unnamed, or uses `version: stored` without a stored version, or a path key does not name a property of a to-one owned child or value object, has more than two names or declares no `source`, or two entries fill the same path of a side or one a path inside the other's | M1.2, M2.8, M2.9, M2.10, M2.11, M2.12 |
| `RIALTO-P026` | A property of a stored entity or projection has no column, child, link, blob or computed value, or more than one, two properties share a column, a storage key names no property, or a column's type or nullability, or the type of a join's `key` column, does not fit its property; or the `order` column of a list is not a `NOT NULL` integer column | P1.5, P1.6, P4.13 |
| `RIALTO-P027` | A batch `wire` pointer does not resolve in the OpenAPI operation, does not point to an array where one is required, or `index` or `status` does not point to an integer | L4.5 |
| `RIALTO-P028` | An update command shape has an `immutable` property | L1.6 |
| `RIALTO-P029` | A `link` operation does not name a to-many reference with a link table, its parameters do not address the owner and the target by identity, or it also declares `lifecycle`, `input` or `transition` | L6.1 |
| `RIALTO-P030` | A `unique` key names a property that is not stored in a column of the entity's table, or the path parameters of an operation address an entity by properties that are neither its identity nor a declared unique key | P3.6, R1.6 |
| `RIALTO-P031` | `deleted` is declared on an operation that does not read, or on an entity without soft deletion; a command carries a property on the marker or `by` column; a delete or restore names no entity, or a restore's storage lacks `restore: true`; a restore declares an `input`; `by` is the marker column, or `by` or `restore` is declared without `soft`; or `subject` is not an entity | P6.3, P6.10, L3.7, R1.7 |
| `RIALTO-P032` | `as: [identity, command]` is used outside a create command, on a property that is not a reference, without the create command shape of its type, or its mapping lacks a `source` per form | L1.7 |
| `RIALTO-P033` | An `output: list<T>` lacks `maxItems` or has a higher one than the API, its success response is not an array of `T`, or it is also a `list` operation; or `maxItems` is declared without `output: list<T>` | R2.7, R2.7a, R2.7b, R2.7c, R2.7d |
| `RIALTO-P034` | A `subject` with `by: actor` names no entity, maps a parameter to its identity, has an input that carries that identity, or belongs to an operation that needs no signed-in caller; or an operation that needs no signed-in caller has an input with a property with role `actor` | R1.8, S4.1 |
| `RIALTO-P035` | A `scope` names a column twice or a column the table lacks, storage entries on one table declare different scopes, a type references a type whose scope has a source it does not declare, a command carries a property on a scope column, or a type with an `actor` entry is reached by an operation that needs no signed-in caller | P6.11 |
| `RIALTO-P036` | A `select` names rules of several entities, its operation references no OpenAPI operation, or it does not resolve in a referenced request body to a string schema whose `enum` contains its keys; a `sets` key is not a property of the entity, or is its identity or state property, `now` names a property that is not an `instant`, `offsetDateTime` or `zonedDateTime` or a value type wrapping one, `null` one that is not nullable, the input of an operation that performs the rule contains the property, or the rule sets `actor` and an operation that needs no signed-in caller performs it; an operation lists an event in `emits` that a rule it performs emits as well; a create performs a rule whose `from` lacks the initial state; or `from` is declared on an operation that is not a delete, or for an entity without `transitions` | L5.6, L5.7, L5.8, L5.9, L5.10 |
| `RIALTO-P037` | An action's `values` pointer does not resolve in the request body of an OpenAPI operation of its operation, its value does not fit the schema there, or its value at the `select` of the operation's transition is not a key of its `rules` | U3.9 |
| `RIALTO-P038` | A `requiredWhen` or `absentWhen` names a property that is not another enum property of the type, a member it does not have, is declared on a non-nullable property, or both are declared and name different properties or one member; a `minimumOf` or `maximumOf` names a property that is not another property of the type with the same ordered scalar; or `uniqueItems` is declared on a property that is not a `list<T>` | D3.6, D3.7, D3.8 |
| `RIALTO-P039` | A `presence` entry is in a `toSource` mapping, its key is not a non-nullable boolean property of the target, its property is not a property of the source, or the source does not keep presence | M3.11 |
| `RIALTO-P040` | A join of two steps is on a collection, in a command or under `generated`; a join on a property without `relation` has a type that is not a scalar or a wrapper of one; a `computed` property is not a non-nullable `int32` or `int64`, is in a command or under `generated`, or counts a property that is not a to-many child or link of the entity | P2.11, P2.12, P2.13 |
| `RIALTO-P041` | A route has a parameter twice, or a route parameter fills properties of different scalars; a `navigation` entry or `home` names a view whose route has parameters, or a view twice, or its `badge` is not the count operation of the entry's list or requires a parameter; a view with tabs has no route, or a tab has no route, a route parameter its view lacks or fills with another scalar, or tabs of its own; a `link` or `open` names a view without a route, a link is on a view without data, or a route parameter the data cannot fill with a scalar of the same type | U5.3, U5.9, U5.10, U5.11 |
| `RIALTO-P042` | A row action's parameter has no source or more than one, or a named or found source is not one value of its scalar; `parameters` on an action that is not a row action, or a list view's own action whose parameter the route does not fill; a `where` names a field or operator the list operation does not declare, or a field that is not a `string` or `uuid`; a column does not resolve, crosses two collections or a map, or does not end at a scalar, enum or wrapper; `list.operation` is neither a list operation nor an `output: list<T>`, or is one and the view declares `filters`, `where` or `pageSize` | U3.10, U6.5, U6.6, U6.7 |
| `RIALTO-P043` | A `visibleWhen` or `enabledWhen` path does not resolve, crosses a collection, is not an enum property with the listed members, or for `actor` not a `string` or `uuid`; or the view has no data for it | U3.11 |
| `RIALTO-P044` | An `options` field does not edit a to-one reference of its operation's input, its operation does not return the referenced entity or a projection with its identity, has an `input`, or has a parameter that neither maps to `label` nor is filled from one route parameter, or `label` does not resolve to a scalar, enum or wrapper | U2.11 |
| `RIALTO-P045` | A `list<T>` under `children` or `links` declares neither `order` nor `orderBy`, or both; `order` or `orderBy` is declared on a `set<T>` or another type that is not a `list<T>`, or `order` on a link without a link table; the `order` column also holds a property, a key, the `version` or a column of a blob, a scope or a to-one child; or an `orderBy` entry names a property twice, or a property that the element type lacks or that is not a `string` or an ordered scalar | P4.13 |
| `RIALTO-P046` | A `command: create` shape leaves a required property of its source uncovered: it does not declare it, and storage does not supply it | D4.2 |
| `RIALTO-P047` | A property, or a shape property together with its source property, declares a lower bound above its upper bound (`minLength` and `maxLength`, `minimum` or `exclusiveMinimum` and `maximum` or `exclusiveMaximum`, `minItems` and `maxItems`), numeric bounds that leave no value of its `int32`, `int64` or `decimal(p,s)`, or a default that its type, nullability or declarative constraints do not admit | D3.1 |
| `RIALTO-P048` | A property of a value object is `relation: owned`, an entity is owned through properties of more than one type, ownership forms a cycle, or an owned entity is an `aggregateRoot` | D2.4, D3.4 |
| `RIALTO-P049` | A `relation` is declared on a type that is not an entity, a union of entities or, for `reference`, the identity type of exactly one entity | D3.9 |
| `RIALTO-P050` | An enum mapping, also of the elements of a list or set or the values of a map, leaves a member of a closed input without a counterpart and declares no `fallback`, leaves an open input without `fallback` or `unknown: keep`, uses `unknown: keep` toward a closed output, names a member a side does not have, declares `members`, `fallback` or `unknown` where neither side is an enum, or, in a `both` mapping, is not one-to-one or maps a closed source onto an open target; or a union mapping declares no `variants`, leaves a discriminator value of the side the values come from without a counterpart, maps two values of the source onto one of the target in a `toSource` or `both` mapping, names a value a side does not have, or maps a value onto one whose variant has no mapping of its own with the variant of the value in a direction it declares | M3.5, M3.5b, M3.5c, M3.5d, M3.5e, M3.5f, M3.10, M4.1 |
| `RIALTO-P051` | A mapping entry fills, in a direction it declares, a property of the output that does not admit null from a property of the input that does: a contract property without `nullable`, or a required property of an external schema that does not admit null, from a `nullable` contract property or one on its path, or a property of an external schema that admits null; unless the entry declares `custom: true`, `presence`, `version: stored`, a `source` per form, or a `converter` for the direction with `nulls: pass` | M3.12 |
| `RIALTO-P052` | A mapping entry maps, in a direction it declares, a pair whose values do not correspond by their JSON form: a scalar and an `array` or `object`, an enum and anything but an enum, a string form or `json`, a collection or named type and a scalar, a list, set or map whose elements or values do not correspond, a schema that admits no value at all, not even null, or a scalar and a schema that the table of M3.13f does not list for it, such as `decimal` and a `number` with `format: double`, `date` and a `string` with `format: date-time`, `uuid` and a `string` with `format: email`, or `instant` and `offsetDateTime` between two contract types; or a value that maps only through a mapping of its own without one in each direction the pair goes: a value object, entity, projection or union, also a reference to an entity whose identity has more than one property, and a schema that is no `$ref` to a schema an entry maps with it, two different such types, or two schemas of which one has `properties`; unless the entry is no pair (M3.12) | M3.1, M3.3, M3.13, M3.13b, M3.13c, M3.13d, M3.13e, M3.13f, M3.13g, M3.13h, M4.1 |

**Machine-readable output (informative).** For editors and CI annotations, a validator can offer its findings as one JSON document, as the reference tooling does with `rialto validate --format json`. The form below is a recommendation. `file` is the file of the finding, for a contract over several files a fragment (K5.5). `line`, `column`, `requirement` and `hint` are null when unknown.

```json
{
  "valid": false,
  "contracts": [{
    "file": "shipment.rialto.yaml",
    "valid": false,
    "diagnostics": [{
      "severity": "error", "code": "RIALTO-K004", "requirement": "K1.2",
      "file": "contract/shipment/operations.rialto.yaml", "line": 42, "column": 15,
      "pointer": "/operations/getShipment/output",
      "message": "Unknown type 'Shipmnt'", "hint": null
    }]
  }]
}
```

## Requirements

### K1. Document

Examples: scenarios S72 of the [Shipment example](../examples/shipment/README.md#6-scenarios); test contracts [`invalid/duplicate-key.yaml`](../examples/contracts/invalid/duplicate-key.yaml), [`invalid/duplicate-name.yaml`](../examples/contracts/invalid/duplicate-name.yaml), [`invalid/enum-property.yaml`](../examples/contracts/invalid/enum-property.yaml), [`invalid/external-ref.yaml`](../examples/contracts/invalid/external-ref.yaml), [`invalid/fragment-duplicate/`](../examples/contracts/invalid/fragment-duplicate/), [`invalid/fragment-include-empty/`](../examples/contracts/invalid/fragment-include-empty/), [`invalid/fragment-include-string/`](../examples/contracts/invalid/fragment-include-string/), [`invalid/fragment-not-a-mapping/`](../examples/contracts/invalid/fragment-not-a-mapping/), [`invalid/fragment-root-section/`](../examples/contracts/invalid/fragment-root-section/), [`invalid/fragment-unsupported-version/`](../examples/contracts/invalid/fragment-unsupported-version/), [`invalid/fragment-version/`](../examples/contracts/invalid/fragment-version/), [`invalid/integer-overflow.yaml`](../examples/contracts/invalid/integer-overflow.yaml), [`invalid/jsonschema-dialect.yaml`](../examples/contracts/invalid/jsonschema-dialect.yaml), [`invalid/jsonschema-missing-version.yaml`](../examples/contracts/invalid/jsonschema-missing-version.yaml), [`invalid/jsonschema-ref-forms.yaml`](../examples/contracts/invalid/jsonschema-ref-forms.yaml), [`invalid/jsonschema-unresolved.yaml`](../examples/contracts/invalid/jsonschema-unresolved.yaml), [`invalid/mapping-not-a-schema.yaml`](../examples/contracts/invalid/mapping-not-a-schema.yaml), [`invalid/mapping-null-as.yaml`](../examples/contracts/invalid/mapping-null-as.yaml), [`invalid/mapping-without-source.yaml`](../examples/contracts/invalid/mapping-without-source.yaml), [`invalid/missing-source.yaml`](../examples/contracts/invalid/missing-source.yaml), [`invalid/navigate-view.yaml`](../examples/contracts/invalid/navigate-view.yaml), [`invalid/not-a-mapping.yaml`](../examples/contracts/invalid/not-a-mapping.yaml), [`invalid/pattern-flags.yaml`](../examples/contracts/invalid/pattern-flags.yaml), [`invalid/pattern-invalid.yaml`](../examples/contracts/invalid/pattern-invalid.yaml), [`invalid/pattern-posix.yaml`](../examples/contracts/invalid/pattern-posix.yaml), [`invalid/projection-circular-path.yaml`](../examples/contracts/invalid/projection-circular-path.yaml), [`invalid/projection-scalar-path.yaml`](../examples/contracts/invalid/projection-scalar-path.yaml), [`invalid/rest-other-source.yaml`](../examples/contracts/invalid/rest-other-source.yaml), [`invalid/schema-two-kinds.yaml`](../examples/contracts/invalid/schema-two-kinds.yaml), [`invalid/storage-ambiguous-table.yaml`](../examples/contracts/invalid/storage-ambiguous-table.yaml), [`invalid/storage-parent-key.yaml`](../examples/contracts/invalid/storage-parent-key.yaml), [`invalid/storage-projection-child.yaml`](../examples/contracts/invalid/storage-projection-child.yaml), [`invalid/storage-union-discriminator.yaml`](../examples/contracts/invalid/storage-union-discriminator.yaml), [`invalid/storage-union-joined.yaml`](../examples/contracts/invalid/storage-union-joined.yaml), [`invalid/storage-union-variant.yaml`](../examples/contracts/invalid/storage-union-variant.yaml), [`invalid/two-documents.yaml`](../examples/contracts/invalid/two-documents.yaml), [`invalid/unknown-key.yaml`](../examples/contracts/invalid/unknown-key.yaml), [`invalid/unknown-source.yaml`](../examples/contracts/invalid/unknown-source.yaml), [`invalid/unknown-type.yaml`](../examples/contracts/invalid/unknown-type.yaml), [`invalid/unresolved-external.yaml`](../examples/contracts/invalid/unresolved-external.yaml), [`invalid/unsupported-version.yaml`](../examples/contracts/invalid/unsupported-version.yaml), [`invalid/wraps-binary.yaml`](../examples/contracts/invalid/wraps-binary.yaml), [`invalid/wrong-source-kind.yaml`](../examples/contracts/invalid/wrong-source-kind.yaml), [`invalid/yaml-alias.yaml`](../examples/contracts/invalid/yaml-alias.yaml), [`invalid/yaml-key.yaml`](../examples/contracts/invalid/yaml-key.yaml), [`invalid/yaml-tag.yaml`](../examples/contracts/invalid/yaml-tag.yaml), [`valid/jsonschema-source.yaml`](../examples/contracts/valid/jsonschema-source.yaml), [`valid/minimal.yaml`](../examples/contracts/valid/minimal.yaml).

- **K1.1** A generator MUST reject a contract whose `rialto` version it does not support (C5.7).
- **K1.2** Every reference MUST resolve to exactly one element. A generator MUST reject a contract with an unresolved or ambiguous reference. A `rest` per source names under each source an operation of that same source (`RIALTO-K004`). The `discriminator` of a `union` under `storage` is a column of the `table` of that union, with `strategy: joined` too, where each variant has a table of its own (`RIALTO-S002`).
- **K1.3** Names MUST be unique within `types` and `shapes` together, and within `operations` and `views` each.
- **K1.4** A generator MUST ignore sections of profiles it does not implement, and MUST reject a request to generate from a section it does not support.
- **K1.5** Two generators that implement the same profile MUST give a contract the same meaning for everything this specification defines, whatever their language.
- **K1.6** Generator configuration, such as package names, output paths and code style, MUST NOT be part of the contract, except under `x-` keys.
- **K1.7** A generator MUST reject a contract that is not valid against the JSON Schema of its `rialto` version. The schema checks structure only. The generator checks K1.2, K1.3 and the form of a type expression (K2.12). A generator run by a tool that has validated the contract meets K1.1, K1.2 and this requirement through that tool, and need not validate again.
- **K1.8** A generator MUST ignore the extension keys of other generators. An extension MUST NOT change the meaning of anything this specification defines (K1.5).
- **K1.9** A tool MUST read the migrations of an SQL source in version order and resolve references against the resulting schema. Files without a version MUST come after those with one. They, and files of the same version, MUST be in code point order of their path relative to the directory before the first segment with `*`. A tool MUST reject a path that matches no file. Tables of one name in two SQL schemas are two tables. A reference names no SQL schema, so one to such a name is ambiguous (K1.2, `RIALTO-S002`).
- **K1.10** A tool that validates a contract MUST report violations of the rules in the [standard diagnostic codes](#standard-diagnostic-codes) table with the identifier listed there (C5.11).
- **K1.11** A YAML contract or fragment MUST use only what JSON can express: every key a string, no anchors or aliases, and no tags other than those of the YAML 1.2 core schema (`!!str`, `!!int`, `!!float`, `!!bool`, `!!null`, `!!map`, `!!seq`). A tool MUST reject one that does not (`RIALTO-K001`).
- **K1.12** A tool follows a `$ref` in a source only when its value is `#` or starts with `#/`. It reads the value as a JSON Pointer from the root of the document. A reference reaches every schema under the place it points at, and through each `$ref` it follows, every schema under that place. A tool MUST reject a reference that reaches any other `$ref`, a `$dynamicRef` or `$recursiveRef`, or a `$id` below the root (`RIALTO-S006`), and name its place in the source. It MUST NOT read another document. Parts that no reference reaches are not checked.
- **K1.13** A reference MUST point into a source of a kind that its key accepts, as listed in the table below. A mapping side MUST also point at a schema: under `#/components/schemas` in an `openapi` or `asyncapi` source, and at any object, the root included, in a `jsonschema` source. A tool MUST reject a reference that does not (`RIALTO-S007`), naming the kind of the source and what the key accepts.
- **K1.14** The dialect of a `jsonschema` source is named by `$schema` at its root: draft-07 (`http://json-schema.org/draft-07/schema`), 2019-09 (`https://json-schema.org/draft/2019-09/schema`) or 2020-12 (`https://json-schema.org/draft/2020-12/schema`). A tool MUST accept these with `http` or `https` and with or without an empty fragment (`#`). Without `$schema` the dialect is 2020-12. A tool MUST reject any other `$schema` (`RIALTO-S008`).

The kinds of source each key accepts (K1.13):

| Key | Kinds |
|---|---|
| `operations.<n>.rest` | `openapi` |
| `auth.scopes.<n>.scheme`, `auth.apiKeys.<n>.scheme` | `openapi` |
| `events.<n>.channel`, `streams.<n>.channel`, `subscriptions.<n>.delivery.deadLetter` | `asyncapi` |
| `storage.<n>.table`, and `table` under `columns`, `columns.<p>.join`, `links` and `union.variants` | `sql` |
| `mappings[i].source`, `mappings[i].target` | `openapi` and `asyncapi` (a schema under `#/components/schemas`), `jsonschema` (an object at any location) |

### K2. Types

Examples: scenarios S27, S28 of the [Shipment example](../examples/shipment/README.md#6-scenarios); test contracts [`invalid/binary-in-list.yaml`](../examples/contracts/invalid/binary-in-list.yaml), [`invalid/binary-max-size.yaml`](../examples/contracts/invalid/binary-max-size.yaml), [`invalid/decimal-form.yaml`](../examples/contracts/invalid/decimal-form.yaml), [`invalid/decimal-precision.yaml`](../examples/contracts/invalid/decimal-precision.yaml), [`invalid/decimal-scale.yaml`](../examples/contracts/invalid/decimal-scale.yaml), [`invalid/decimal-wraps.yaml`](../examples/contracts/invalid/decimal-wraps.yaml), [`invalid/discriminator-type.yaml`](../examples/contracts/invalid/discriminator-type.yaml), [`invalid/map-key.yaml`](../examples/contracts/invalid/map-key.yaml), [`invalid/type-expression-space.yaml`](../examples/contracts/invalid/type-expression-space.yaml), [`invalid/type-expression.yaml`](../examples/contracts/invalid/type-expression.yaml), [`valid/type-expressions.yaml`](../examples/contracts/valid/type-expressions.yaml).

- **K2.1** Generated code MUST represent every value of a scalar type exactly. `int64` and `decimal` values MUST NOT pass through binary floating point, also not when they are JSON numbers.
- **K2.2** A `decimal(p,s)` value is judged as it would be written with exactly `s` fraction digits: when that loses a digit, or gives more than `p` digits, it MUST be rejected with code `precision`. Zeros at the end of the fraction do not count, so `1.50` is a `decimal(2,1)`, and `12` is no `decimal(2,1)`, as `12.0` has three digits. It MUST NOT be rounded.
- **K2.3** An `instant` MUST be written in UTC with `Z`. An `offsetDateTime` MUST keep its offset, and a `zonedDateTime` its zone name. A value of one of these types MUST NOT be converted into another except through a `converter` (M3.13g).
- **K2.4** `date`, `localTime` and `localDateTime` MUST NOT be converted from or into a point in time without a declared time zone.
- **K2.5** A `duration` with year or month components, and a `period` with time components, MUST be rejected.
- **K2.6** A generator whose regular expression engine differs from ECMA-262 MUST translate `pattern` faithfully, or reject a pattern it cannot translate.
- **K2.7** A value of a closed enum that is not a member MUST be rejected. A value of an extensible enum that is not a member MUST be preserved through decoding and encoding, and generated code MUST distinguish it from the declared members.
- **K2.8** Each variant of a union MUST be a different type, so that it has one discriminator value. Encoding MUST write the variant's value in the discriminator property. Decoding MUST select the variant by it, and MUST reject an unknown value. A variant need not declare the discriminator as a property. When it does, its type MUST be `string`.
- **K2.9** NaN and infinite `float64` values MUST NOT be produced. Encoding one MUST fail.
- **K2.10** A `json` value MUST pass through as the same JSON value: numbers keep their exact value (K2.1) and no member is added or dropped. It has no constraints, and it MUST NOT be a query field.
- **K2.11** A `binary` property MUST declare `maxSize` and MUST NOT be an element of a collection, a map value or a query field. It has no JSON representation: a type or shape that an operation carries as JSON MUST NOT contain one (`RIALTO-P021`).
- **K2.12** A type expression MUST follow the rules for type expressions in [types](#types), and so MUST the scalar of `wraps`, which is never `binary`. A tool MUST reject one that does not (`RIALTO-K006`), such as `list<list<int32>>`, `string?`, `map<boolean, string>`, `map<Point, string>` for a value `Point`, `decimal(2,3)`, `decimal(39,2)`, `decimal(10)`, `decimal(010,2)` or `list< string >`. The restrictions on `binary` in collections and maps are K2.11 (`RIALTO-P021`).
- **K2.13** Generated code MUST write a value of a date or time type in the written form of [dates and times on the wire](#dates-and-times-on-the-wire), so that equal values have the same text. It MUST read that form and each form listed there as also read, and MUST reject any other text. It MUST NOT write a form that it only reads.
- **K2.14** Generated code MUST reject a value of a date or time type outside the values of [dates and times on the wire](#dates-and-times-on-the-wire), when it reads one and when it would write one, and MUST NOT round it to one that fits. It MUST keep a value to the nanosecond (K2.1), with a representation of its own where the date and time type of its platform keeps less.
- **K2.15** Generated code that holds a time zone database MUST reject a `zonedDateTime` whose zone name is not in it, or whose offset is not the offset of that zone at that moment. It MUST NOT correct the offset or the clock to one that fits. Code without the database reads the zone name as it is written.

### K3. Descriptions

Examples: scenarios S58 of the [Shipment example](../examples/shipment/README.md#6-scenarios).

- **K3.1** A `description` MUST NOT change the behavior of generated code. Two contracts that differ only in descriptions MUST produce code that behaves the same.
- **K3.2** A generator SHOULD emit descriptions as documentation comments in the generated code, so that code-first export reproduces them (C8.2).

### K4. Remote sources

Examples: test contracts [`invalid/lock-directory/`](../examples/contracts/invalid/lock-directory/), [`invalid/lock-other-contract/`](../examples/contracts/invalid/lock-other-contract/), [`invalid/missing-source.yaml`](../examples/contracts/invalid/missing-source.yaml).

- **K4.1** A tool MUST read a remote source only when the SHA-256 of its content equals the hash in the lock of the contract. A remote source not in the lock yet MUST be fetched and added to it.
- **K4.2** A tool MUST reject a remote source whose content differs from its locked hash, and MUST NOT change a locked hash except by an explicit update command.
- **K4.3** A tool MUST be able to work offline from a cached copy that matches the lock, and MUST reject a remote source it can neither fetch nor find in its cache. It MUST NOT fall back to another version.
- **K4.4** A remote source MUST use `https`.
- **K4.5** A tool MUST report `RIALTO-K010` when the lock of the contract exists but cannot be read as a lock, such as when it is a directory. It MUST also report it when it needs to add or change an entry and cannot write the lock. The error names the lock and the sources it could not pin. The tool MUST still report its other findings, and MUST NOT treat an unreadable lock as empty. A lock with a top-level key that the tool does not know was written by a newer version: the tool reads it, but MUST NOT write it, as it would drop that key.
- **K4.6** The lock of a contract MUST be a file in the directory of its root. Its name is the root's file name without a trailing `.yaml`, `.yml` or `.json`, then without a trailing `.rialto`, followed by `.rialto.lock`. So `shipment.rialto.yaml` and `shipment.yaml` both have `shipment.rialto.lock`. A tool MUST NOT read or write a lock of another name, and MUST NOT change the lock of another contract.
- **K4.7** A tool MUST write the file name of the root under `contract` in every lock it writes. It MUST report `RIALTO-K010` for a lock that holds entries but no `contract`, or whose `contract` is not the file name of the root. It MUST then treat the lock as unreadable (K4.5).

### K5. Contract over several files

Examples: test contracts [`invalid/duplicate-name.yaml`](../examples/contracts/invalid/duplicate-name.yaml), [`invalid/fragment-duplicate/`](../examples/contracts/invalid/fragment-duplicate/), [`invalid/fragment-include-empty/`](../examples/contracts/invalid/fragment-include-empty/), [`invalid/fragment-include-missing/`](../examples/contracts/invalid/fragment-include-missing/), [`invalid/fragment-include-string/`](../examples/contracts/invalid/fragment-include-string/), [`invalid/fragment-root-key/`](../examples/contracts/invalid/fragment-root-key/), [`invalid/fragment-root-section/`](../examples/contracts/invalid/fragment-root-section/), [`invalid/fragment-single-section/`](../examples/contracts/invalid/fragment-single-section/), [`invalid/fragment-unsupported-version/`](../examples/contracts/invalid/fragment-unsupported-version/), [`invalid/fragment-version/`](../examples/contracts/invalid/fragment-version/), [`invalid/integer-overflow.yaml`](../examples/contracts/invalid/integer-overflow.yaml), [`invalid/jsonschema-missing-version.yaml`](../examples/contracts/invalid/jsonschema-missing-version.yaml), [`invalid/mapping-null-as.yaml`](../examples/contracts/invalid/mapping-null-as.yaml), [`invalid/mapping-without-source.yaml`](../examples/contracts/invalid/mapping-without-source.yaml), [`invalid/pattern-flags.yaml`](../examples/contracts/invalid/pattern-flags.yaml), [`invalid/pattern-invalid.yaml`](../examples/contracts/invalid/pattern-invalid.yaml), [`invalid/pattern-posix.yaml`](../examples/contracts/invalid/pattern-posix.yaml), [`invalid/schema-two-kinds.yaml`](../examples/contracts/invalid/schema-two-kinds.yaml), [`invalid/unknown-key.yaml`](../examples/contracts/invalid/unknown-key.yaml), [`invalid/unsupported-version.yaml`](../examples/contracts/invalid/unsupported-version.yaml), [`invalid/wraps-binary.yaml`](../examples/contracts/invalid/wraps-binary.yaml), [`valid/fragments-recursive/`](../examples/contracts/valid/fragments-recursive/), [`valid/fragments/`](../examples/contracts/valid/fragments/).

- **K5.1** A tool MUST give a contract and its bundled form the same meaning. Bundling MUST NOT drop, change or reorder elements within a section.
- **K5.2** A tool MUST reject an `include` path that matches no file, and a fragment that declares `info`, `sources` or `include`.
- **K5.3** A tool MUST reject a fragment whose `rialto` version differs from the root's (K1.1).
- **K5.4** A tool MUST reject a name declared in two files of the same section (K1.3), and a section or top-level extension key that belongs in one file and appears in two.
- **K5.5** A diagnostic about an element of a fragment MUST name that fragment and the location in it (C5.1).
- **K5.6** The bundled form and every fragment MUST each be valid against the JSON Schema (K1.7): the bundled form against the contract, a fragment against `$defs/fragment`.

## Rationale

- **One document for all layers.** Cross-language generation needs one shared input. Separate files per layer would each need their own correspondence rules.
- **References to OpenAPI and SQL instead of copies.** Those standards stay authoritative for wire and storage, and keep their tooling. The contract adds only correspondence and meaning.
- **YAML and JSON (K1.11).** YAML is pleasant to write, and JSON easy to generate and validate. Restricting YAML to the JSON data model keeps them equivalent. A tag or a key that is not a string has no JSON form, so a tool would have to drop or change it. An alias makes a document whose meaning depends on expanding it, and which can grow exponentially when expanded.
- **No generator configuration in the contract.** The contract is shared between languages; package names and code style are not.
- **A JSON Schema, not prose only (K1.7).** Every language has a JSON Schema validator, so generators reject malformed contracts identically.
- **One JSON form per type (K2).** A backend and a frontend only agree on a value if they agree on its text. RFC 3339, RFC 9557, ISO 8601 and RFC 4648 already define these forms.
- **Write strictly, read leniently, accept only valid values (K2.13).** A contract is implemented on several platforms, each with its own standard date and time library. Those libraries agree on the values but not on every detail of the text: some leave out seconds that are zero, write a fraction in groups of three digits, leave out a zone that is a fixed offset, or put a sign before each part of a duration. A specification that rejected those forms would make the default output of a platform invalid, and every implementation would need a formatter of its own to work with the others. Reading each form that such a library writes for a valid value, and writing one form that all of them read, lets the defaults work together, and equal values keep one text. Every form read is one of ISO 8601, RFC 3339 or RFC 9557, or a form that a common library writes for a valid value, such as a sign before each part of a duration or `UTC+01:00` as a zone, so reading leniently never accepts text that is no date or time.
- **Stricter than the standards where the platforms differ (K2.13, K2.14).** A second 60, an hour 24, a space for `T`, a fraction of more than nine digits and the basic format of ISO 8601, such as `20261031T093000Z`, are valid in one of the standards, but not every common library reads them. Reading them on some platforms only would make a value fail far from where it was written.
- **Offsets in whole minutes (K2.14).** RFC 3339 and RFC 9557 write an offset in hours and minutes only, and common libraries read no other. An offset with seconds occurs only in local mean time, before standard time was adopted. Such a moment is sent as an `instant`, or as a `localDateTime` with its zone in a property of its own.
- **`Z` for UTC (K2.3, K2.13).** RFC 9557 lets `Z` say that the local offset is unknown, and `+00:00` that it is UTC. Common libraries write `Z` for both, so an `offsetDateTime` keeps the offset and not whether it was known: `+00:00` and `-00:00` are read as UTC, and written as `Z`.
- **Zone names as written (K2.13, K2.15).** A client often has no time zone database. It can neither check a name nor bring it into the case the database uses, so it keeps the name as it is written, and the side that holds the database checks it.
- **No silent correction of a zone (K2.15).** A library that moves an offset that does not fit its zone to one that does changes the clock that was sent, and the receiver cannot tell. Rejecting it puts the error at its source, as K2.14 does for a value out of range.
- **`localTime`, and no type for a time with an offset (K2.3).** The name says what `localDateTime` says: no offset. It also keeps the type apart from `format: time` of JSON Schema, RFC 3339 `full-time`, which always has an offset (M3.13f). A time with an offset and without a date names no point in time, because daylight saving time changes the offset of a zone, and few platforms have a type for it: such a value is a `string`.
- **Years 0001..9999 and offsets within ±14:00 (K2.14).** Several common date and time types and databases have no year 0000 and no offset beyond ±14:00, and no zone has such an offset today. The years hold for the date in UTC too, so that a platform that keeps a moment in UTC with its offset holds every value.
- **A `period` within 32 bits (K2.14).** Common period types keep each part in a signed 32-bit integer. Weeks count as days, so they are bounded together with the days.
- **A grammar next to the lists (K2.13).** The lists say what a text means, and the grammar says exactly which texts are read. Where the vectors are examples, the grammar and the rules decide.
- **Values that every platform holds (K2.14).** A value that one platform cannot hold, such as a year beyond 9999 or a period of one year minus two months, fails there, far from where it was made. Rejecting it where it is written puts the error at its source, as K2.9 does for NaN. Nanoseconds are the finest precision that common date and time libraries keep, and a representation that keeps less would round a value it received (K2.1). The bound of a `duration` is the smallest of the common types that keep nanoseconds, a signed 64-bit count of them, as Go's `time.Duration` has it; Java's `Duration`, JavaScript's `Temporal.Duration` and Dart's `Duration` on the VM hold more. A bound as wide as the years of an `instant` would make such a type unusable for every value, for durations that do not occur: a span of centuries is a `period` (K2.5).
- **An uninterpreted `json` type (K2.10).** Some data, such as the raw response of another system kept for later processing, has no schema of its own. A typed contract can only carry it as opaque JSON, and saying so is better than a string with JSON inside.
- **Exact numbers (K2.1, K2.2).** Amounts of money and identifiers break silently when a JSON parser turns them into doubles. Rounding hides the error instead of reporting it.
- **Decimals up to 38 digits (K2.12).** 38 is the largest precision SQL Server, Oracle, Snowflake, Db2 and BigQuery store, so a valid contract can be stored on every common database. Money and identifiers never need more. Every platform can hold 38 digits exactly, if not always natively (.NET `decimal` holds 28). A plain `decimal` has no limit, for a contract that leaves the precision to its sources.
- **Instant, offset, zone and local time are different types (K2.3, K2.4).** "09:00 in Amsterdam", "09:00+01:00" and "08:00Z" are different facts once daylight saving time or a meeting place changes. Converting implicitly loses the difference. A contract therefore names the type, not a general date-time. The type says what a value keeps, how two values compare, and how a value is stored. Reading leniently within one type already accepts the texts that the platforms write for its values.
- **Extensible enums (K2.7).** A client released before a new member was added must keep working. Preserving the unknown value makes adding a member a compatible change.
- **Unions with a discriminator (K2.8).** It is how OpenAPI (`oneOf` with `discriminator`) and most languages (sealed types) express alternatives. Decoding by trial is ambiguous. The discriminator belongs to the union and the wire, not to the variants: in Kotlin and Dart the variant's class already is the distinction.
- **Descriptions are documentation only (K3).** Behavior must follow from declarations a generator can check, and prose cannot be checked. Copy shown to end users stays in message keys (U1.5), so it can be translated.
- **Type expressions checked by the tool, not the schema (K1.7, K2.12).** A schema pattern can only say that a type is wrong. The tool can say why, with `RIALTO-K006` or `RIALTO-P021` at the property, and report the other findings of the contract in the same run.
- **Standard diagnostic codes (K1.10).** Shared test contracts and multi-language tooling only agree on why an invalid contract failed when they report the same code for the same violation.
- **Pinned remote sources (K4).** A contract that refers to an API another team publishes must build the same way tomorrow. A hash makes an upstream change visible as a deliberate update with a diff, instead of a surprise in a later build.
- **One lock per contract, named after it (K4.6).** What a lock pins belongs to one contract. Contracts in one directory that shared a lock would each remove the other's entries as unused, and the next run would pin whatever upstream serves then, without the check of K4.2. A rule that only one contract may live in a directory could not be checked by a tool that is given one contract. A name that follows the root lets a tool find the lock without searching, and the `.rialto` in it keeps it apart from the locks of other tools. One lock per directory with a section per contract was rejected: every contract would write the same file, with merge conflicts between unrelated changes.
- **The lock names its contract (K4.7).** Two roots that differ only in extension or case, or a lock copied along with a contract, would otherwise share a lock without anyone noticing. The name in the file makes that an error instead of a silent new pin.
- **Fragments merged by name, not by `$ref` (K5).** Elements of a contract already refer to each other by name, so files merge without an index of pointers, and a duplicate is the same error as in one file. JSON `$ref` would need such an index, and the bundlers built for OpenAPI do not read other kinds of documents.
- **One bundled form (K5.1).** How a team splits its files is its own choice; generators in other languages, compatibility checks and published contracts keep one document as input.
- **Migrations as a source (K1.9).** A service's schema exists as its migrations. Pointing at them avoids a second, hand-kept schema file that drifts.
- **JSON Schema as a source, but not Protobuf or Avro.** Teams share schemas without an API around them, such as an address schema used by several services or the payload in a schema registry. JSON Schema shares the JSON data model of K2 and is already how OpenAPI and AsyncAPI describe their payloads, so a reference into it works the same way. Protobuf and Avro have binary forms of their own and stay outside version 1. A JSON Schema has no `info.version`, so for a `jsonschema` source the `version` in the contract is the only one.
- **Only local `$ref` (K1.12).** Following a `$ref` to another document would read a document that is not in `sources`, outside the lock (K4.1). Bundling the schema into one document keeps every input pinned. Only a JSON Pointer is followed, because `$id`, anchors and dynamic references resolve differently per dialect and resolver. A `$ref` in a part the contract does not use is allowed: AsyncAPI documents, for example, often refer to Avro schemas.
- **The kind of source per key (K1.13).** A storage table in an OpenAPI document, an operation in an SQL schema or a mapping onto a path item resolves as a pointer or a name, but means nothing. Reporting it at the key says what is wrong, before a generator fails on it.
- **Extensions named after their generator (K1.8).** Two generators can then extend the same element without a clash, and a reader knows which generator gives a key meaning.
