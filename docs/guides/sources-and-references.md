# Sources and references

A contract builds on the documents a service already has: its OpenAPI document, its AsyncAPI document, its SQL
schema, and JSON Schema documents it shares with others. This guide explains how a contract declares those documents under `sources`, how it points into them with
a `<source>#<location>` reference, and how an SQL source can be the migrations of a service. It is for contract
authors and for builders of Rialto tooling. It is informative: the rules are those of
[Sources and references](../../spec/contract.md#sources-and-references) and
[K1](../../spec/contract.md#k1-document), and this guide cites them rather than repeating them.

## Why

OpenAPI, AsyncAPI and SQL already describe the wire format, the event channels and the shape of the database, and
they have mature tooling. They stay the authoritative source for what they describe
([Sources of truth](../../spec/overview.md#sources-of-truth)). The contract does not copy them. It refers to their
elements and adds what they cannot express: how those elements correspond to each other and to the domain.

That gives three properties:

- **One place per fact.** A schema, a channel or a column is defined once, in the document that owns it. The
  contract only points at it.
- **Checked references.** Every reference must resolve to exactly one element (K1.2). A reference to a schema, table
  or column that does not exist fails validation with `RIALTO-S002`. A tool diagnoses contradictions between the
  sources instead of letting one redefine another ([C5.3](../../spec/core.md#c5-validation-configuration-and-diagnostics)).
- **No second schema.** An SQL source can point at the migrations of a service (K1.9). The schema the contract checks
  against is the one the migrations produce, not a hand-kept copy.

## How it works

```yaml
rialto: "1.0.0"
info: {name: shipment, version: 2.0.0}
sources:
  api: {kind: openapi, path: openapi.json, version: 2.0.0, status: current}
  db: {kind: sql, path: "db/migration/*.sql", dialect: postgresql}
types:
  Shipment: {kind: entity, identity: [id], properties: {id: {type: uuid}}}
mappings:
  - source: api#/components/schemas/Shipment
    target: Shipment
    direction: toTarget
    properties:
      id: {source: id}
storage:
  Shipment: {table: db#shipment, columns: {id: public_id}}
```

- **A source** has a short name under `sources`, such as `api` or `db`. The name starts with a lowercase letter and
  holds only letters and digits: `apiV2`, not `api-v2`.
- **`kind`** is `openapi`, `asyncapi`, `jsonschema` or `sql`. A `jsonschema` source is a JSON Schema document on its
  own, in JSON or YAML, such as a `label.schema.json` that another team shares without an API around it.
- **`path`** is relative to the contract, or an `https` URL. A source at a URL is a remote source: it is pinned in the
  lock of the contract, as the guide [Remote sources and the lock](remote-sources.md) explains.
- **`version` and `status`** are required for an `openapi`, `asyncapi` or `jsonschema` source, and not allowed for an `sql`
  source. `status` is `current` or `deprecated`. A contract can list several versions of one API as separate sources.
- **`deprecated`, `sunset` and `successor`** belong to a source with `status: deprecated`. `deprecated` is then
  required. `successor` names another source of the contract.
- **`dialect`** is required for an `sql` source, and not allowed for the others.

A source entry that breaks these rules is `RIALTO-K002`: the JSON Schema checks them (K1.7).

### References

A reference has the form `<source>#<location>`. What the location is depends on the kind of the source:

| Kind | Location | Example |
|---|---|---|
| `openapi`, `asyncapi`, `jsonschema` | a JSON Pointer ([RFC 6901](https://www.rfc-editor.org/rfc/rfc6901)) into the document | `api#/components/schemas/Shipment`, `label#/$defs/ShippingLabel` |
| `sql` | `table` or `table.column` | `db#shipment`, `db#shipment.version` |

A name without `#` refers to an element of the contract itself, such as a type, an operation or a view.

In `storage`, the `table` is a reference, such as `db#shipment`. A column under `columns` is a plain column name of
that table, such as `public_id`; it resolves as `db#shipment.public_id`.

### The whole document

A reference with nothing after the `#` points at the whole document. Use it when the document itself is the schema,
as a shared `label.schema.json` often is:

```yaml
sources:
  label: {kind: jsonschema, path: label.schema.json, version: 1.2.0, status: current}
mappings:
  - source: label#
    target: Label
    direction: toTarget
    properties:
      code: {source: code}
```

This only works for documents. An SQL source has no "whole document" to point at, so `db#` does not resolve
(`RIALTO-S002`).

A JSON Schema document names its dialect in `$schema`: draft-07 (`http://json-schema.org/draft-07/schema`),
2019-09 (`https://json-schema.org/draft/2019-09/schema`) or 2020-12 (`https://json-schema.org/draft/2020-12/schema`),
with `http` or `https` and with or without a `#` at the end. Without `$schema` it is 2020-12, as in OpenAPI 3.1. Any
other `$schema` is rejected (`RIALTO-S008`).

### `$ref` stays inside the document

Schemas often point to other schemas with `$ref`. A tool follows a `$ref` only when it is a JSON Pointer into the
same file, such as `"$ref": "#/$defs/Address"`. Another file is not listed under `sources`, so it is not pinned in the
lock. Bundle the schema into one file instead.

| In a schema your contract uses | Result |
|---|---|
| `"$ref": "#/$defs/Address"` | followed |
| `"$ref": "address.schema.json"` | `RIALTO-S006` |
| `"$ref"` with the document's own `$id` or file name, such as `"label.schema.json#/$defs/Address"` | `RIALTO-S006`: write `#/$defs/Address` |
| `"$ref": "#address"`, an anchor | `RIALTO-S006` |
| `$dynamicRef` or `$recursiveRef` | `RIALTO-S006` |
| a `$id` below the root | `RIALTO-S006` |

A schema your contract uses includes everything under it, also `not`, `if`, `then`, `else` and its own `$defs`, and
everything under each `$ref` it follows ([`invalid/jsonschema-ref-forms.yaml`](../../examples/contracts/invalid/jsonschema-ref-forms.yaml)).

A `$ref` to another file elsewhere in the document, in a part your contract does not use, is fine. AsyncAPI
documents, for example, often refer to Avro schemas.

### Each key expects a certain kind of source

A REST operation lives in an OpenAPI document, a table in an SQL schema, and so on. Pointing a key at the wrong kind
of source is rejected (`RIALTO-S007`, K1.13), even if the location happens to exist there:

| Where the reference is | It must point into |
|---|---|
| the `rest` of an operation | an `openapi` source |
| the `scheme` of an auth scope or API key | an `openapi` source |
| the `channel` of an event or stream, the `deadLetter` of a subscription | an `asyncapi` source |
| every `table` under `storage` (also in `columns`, `join`, `links` and union variants) | an `sql` source |
| the `source` or `target` of a mapping | a schema under `#/components/schemas` in an `openapi` or `asyncapi` source, or any object in a `jsonschema` source |

For example, `{source: db#member, target: Thing}` is rejected: a mapping cannot point into an SQL table. So are
`api#` and `api#/paths/~1things`: a mapping side is a schema ([`invalid/mapping-not-a-schema.yaml`](../../examples/contracts/invalid/mapping-not-a-schema.yaml)). Put an inline schema under
`components/schemas` to map it. The exact
keys are listed under [K1.13](../../spec/contract.md#k1-document).

### Migrations

An `sql` source is one SQL file, or the migrations of a service: a `path` with `*` or `**`, as in
[`include`](../../spec/contract.md#contract-over-several-files). `*` matches any characters within one segment of the
path, `**` any number of segments.

```sql
-- db/migration/V1__create_shipment.sql
CREATE TABLE shipment (public_id UUID PRIMARY KEY, status TEXT NOT NULL);
```

```sql
-- db/migration/V2__add_version.sql
ALTER TABLE shipment ADD COLUMN version BIGINT NOT NULL DEFAULT 0;
```

The schema is the result of applying the matched files in version order (K1.9). The version is the number after a
leading `V` up to `__`, compared part by part, so `V1.10__` comes after `V1.9__`. Files without a version come after
the versioned ones, in code point order of their path from the directory before the first `*`, so moving or bundling the
contract does not change the order. After the two files above, `db#shipment.version` resolves.

## Scenarios

### Loading a source

| Situation | What the tool does | Diagnostic |
|---|---|---|
| The file exists and can be read | Reads it; references into it can resolve | — |
| The file does not exist | Rejects the source | `RIALTO-S001` |
| An OpenAPI, AsyncAPI or JSON Schema file is not valid YAML or JSON, or not a mapping | Rejects the source | `RIALTO-S001` |
| A JSON Schema file names a `$schema` other than draft-07, 2019-09 or 2020-12 | Rejects the source | `RIALTO-S008` ([`invalid/jsonschema-dialect.yaml`](../../examples/contracts/invalid/jsonschema-dialect.yaml)) |
| A migrations path matches one or more files | Reads them in version order as one schema (K1.9) | — |
| A migrations path matches no file | Rejects the source (K1.9) | `RIALTO-S001` |
| The path is a URL | Reads the source as a [remote source](remote-sources.md) | `RIALTO-S003`, `RIALTO-S004`, `RIALTO-S005` |
| A source cannot be loaded | Reports it at the `path` of the source, and still runs the other checks | `RIALTO-S001` |

### Resolving a reference

| Situation | What the tool does | Diagnostic |
|---|---|---|
| `api#/components/schemas/Shipment` points at an element of the document | Resolves it | — |
| The JSON Pointer points at nothing | Rejects the reference | `RIALTO-S002` |
| `label#` names the whole document | Resolves it to the root of the document | — |
| `db#` names a whole SQL source | Rejects the reference | `RIALTO-S002` |
| The schema the reference points at, or a schema it includes, has a `$ref` to another file | Rejects the reference; the message names the place of that `$ref` | `RIALTO-S006` |
| The key does not accept the kind of the source, such as a mapping onto `db#member` | Rejects the reference | `RIALTO-S007` |
| `db#shipment` names a table of the schema | Resolves it | — |
| `db#shipment.version` names a table without that column, or a table the schema lacks | Rejects the reference | `RIALTO-S002` |
| `db#orders`, where the migrations make `app.orders` and `audit.orders` | Rejects the reference: a reference names no SQL schema, so it could mean either table | `RIALTO-S002` |
| The name before `#` is not under `sources` | Rejects the reference | `RIALTO-K004` |
| A `rest` per source with `apiV1: api#/paths/~1shipments/get` | Rejects the reference: the key names another source than the reference | `RIALTO-K004` |
| The source is declared but could not be loaded | Reports nothing more: the `RIALTO-S001` of the source is the finding | — |

## Edge cases

| Situation | What happens |
|---|---|
| A location in an OpenAPI or AsyncAPI source without a leading `/`, such as `api#components/schemas/Shipment` | It is no JSON Pointer, so it does not resolve: `RIALTO-S002`. |
| A key with `/` or `~` in it, such as the path `/shipments` | Escaped as in RFC 6901: `~1` for `/`, `~0` for `~`. `api#/paths/~1shipments/get` is the GET operation of `/shipments`. |
| An SQL reference in another case than the DDL, such as `db#SHIPMENT` for `CREATE TABLE shipment` | Resolves: table and column names are compared without regard to case. |
| A `$ref` to another file in a part of the document no reference uses | Not an error; the other file is not read. |
| Two SQL schemas with a table of the same name that no reference uses | Not an error. A statement such as `ALTER TABLE audit.orders` changes the table of that schema only. |
| A source that no reference uses | It is still loaded. A missing file is `RIALTO-S001` ([`invalid/missing-source.yaml`](../../examples/contracts/invalid/missing-source.yaml)). |
| `V1.10__` and `V1.9__` | Compared part by part as numbers: `V1.9__` first. |
| A timestamp as version, such as `V20261120120000__` | A number like any other; it comes after `V10__`. |
| Migrations in subdirectories, with `db/**/*.sql` | Ordered by version over all directories, not per directory. |
| A file without a version, such as `a_repeatable.sql` | After every versioned file, in code point order of the path from the directory before the first `*`. |
| `db/**` | Matches every file below `db`, also one that is not SQL. |
| A `successor` that is not a source of the contract | `RIALTO-K004`. |
| Two versions of one API | Two sources, each with its own name, `version` and `status`, such as `apiV1` and `apiV2`. |
| A contract over several files | Only the root declares `sources`; a fragment that does is `RIALTO-K008` (K5.2). A reference in a fragment resolves against the sources of the root, and a local `path` is relative to the root. See the guide [Contracts over several files](contracts-over-several-files.md). |

## Design decisions

From the [rationale](../../spec/contract.md#rationale) of the specification:

- **References to OpenAPI and SQL instead of copies.** Those standards stay authoritative for wire and storage and
  keep their tooling; the contract adds only correspondence and meaning.
- **Migrations as a source (K1.9).** A service's schema exists as its migrations; pointing at them avoids a second,
  hand-kept schema file that drifts.
- **JSON Schema as a source, but not Protobuf or Avro.** JSON Schema shares the JSON data model of the contract and is
  already how OpenAPI and AsyncAPI describe their payloads; Protobuf and Avro have binary forms of their own.
- **Only local `$ref` (K1.12).** Following a `$ref` to another file would read a document that is not in `sources`,
  outside the lock.
- **The kind of source per key (K1.13).** A table in an OpenAPI document resolves as a pointer but means nothing;
  reporting it at the key says what is wrong.
- **Standard diagnostic codes (K1.10).** Shared test contracts and multi-language tooling only agree on why an
  invalid contract failed when they report the same code for the same violation: `RIALTO-S001` for a source that
  cannot be read, `RIALTO-S002` for a reference that does not resolve.

Following from the requirements:

- **Every reference resolves to exactly one element (K1.2).** A contract with a reference that lands nowhere is
  rejected, not generated from.

## Requirements

| Requirement | In short |
|---|---|
| [K1.2](../../spec/contract.md#k1-document) | Every reference resolves to exactly one element |
| [K1.7](../../spec/contract.md#k1-document) | The contract, its `sources` included, is valid against the JSON Schema |
| [K1.9](../../spec/contract.md#k1-document) | Read migrations in version order; reject a path that matches no file |
| [K1.10](../../spec/contract.md#k1-document) | Report violations with the standard diagnostic codes |
| [K1.12](../../spec/contract.md#k1-document) | Follow a `$ref` only within the same file |
| [K1.13](../../spec/contract.md#k1-document) | Each key accepts references into certain kinds of source only |
| [K4](../../spec/contract.md#k4-remote-sources) | Remote sources; see [Remote sources and the lock](remote-sources.md) |
| [K5.2](../../spec/contract.md#k5-contract-over-several-files) | A fragment declares no `sources` |

| Code | Meaning |
|---|---|
| `RIALTO-K002` | A source entry violates the JSON Schema, such as an `sql` source without `dialect` |
| `RIALTO-K004` | A reference names a source that is not declared, or a `successor` is not a source |
| `RIALTO-K008` | A fragment declares `sources` |
| `RIALTO-S001` | A source file cannot be read or parsed, or a migrations path matches no file |
| `RIALTO-S002` | A reference `<source>#<location>` does not resolve |
| `RIALTO-S006` | The schema a reference points at has a `$ref` to another file |
| `RIALTO-S007` | A reference points into a source of a kind its key does not accept |
| `RIALTO-S008` | A JSON Schema file names a `$schema` that is not draft-07, 2019-09 or 2020-12 |

All codes are in the [standard diagnostic codes](../../spec/contract.md#standard-diagnostic-codes).
