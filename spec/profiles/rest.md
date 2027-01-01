# REST profile

Status: Profile of Specification 1.0.0-rc.1. Requirements use the prefix R and follow the [core](../core.md) conventions.

## Purpose

The REST profile connects contract operations to an OpenAPI document and defines what generated wire models, clients and server adapters must preserve. The OpenAPI document stays authoritative for the wire format; the contract adds which types and shapes an operation carries and how preconditions work. Business logic stays in authored handlers.

The [handbook](../../handbook/rest.md) explains this profile to contract authors, with examples. It is informative.

## Example

From [shipment.rialto.yaml](../../examples/shipment/shipment.rialto.yaml) and [openapi.json](../../examples/shipment/openapi.json):

```yaml
operations:
  patchShipmentNote:
    rest:
      apiV1: apiV1#/paths/~1shipments~1{shipmentId}/patch
      api: api#/paths/~1shipments~1{shipmentId}/patch
    parameters:
      shipmentId: id
    lifecycle: update
    input: PatchShipmentNote
    output: Shipment
    precondition:
      token: If-Match
      version: stored
    handler: authored
    deprecated:
      since: '2026-11-05'
      sunset: '2027-11-01'
      successor: patchShipmentContents
```

```text
PATCH /shipments/{shipmentId}     security: oauth [shipments:write]   (document default: shipments:read)
  If-Match: required
  body:     required; note: string | null (max 280 characters), optional
  responses: 200, 400, 401, 403, 404, 409, 412, 422, 428, 429, 500, 503
```

The body is required, but `note` is optional and nullable: `{}` leaves the note alone, `{"note": null}` clears it. The effective security is `shipments:write` only; the document default does not add `shipments:read`. A missing If-Match gives 428 and a stale one 412; neither may become an unconditional write.

## Terms

| Term | Meaning |
|---|---|
| Effective security | The security requirements of one operation after OpenAPI inheritance and overrides. Alternatives (OR) and combined schemes (AND) are kept as such. |
| Wire presence | Whether a property, body or parameter is on the wire, independent of whether its value may be null. |
| Compatibility direction | Which side must keep working after a change: an existing client against a new server, or the reverse. |
| Concurrency token | A precondition value, such as an ETag, whose meaning the contract defines. Never inferred from an ID or integer field. |

## Contract

`operations`, keyed by operation name:

| Key | Value | Meaning |
|---|---|---|
| `rest` | ref or `{<source>: ref}` | OpenAPI operation(s) exposing it (map when versioned); omit for a local callback |
| `parameters` | `{<param>: <path>}` | Maps each OpenAPI path or query parameter to a property path, e.g. `{shipmentId: id}` (R1.5) |
| `input`, `output` | type or shape (`output` also `list<T>`) | Request and response data; `list<T>` is a plain list, an array without pages, and requires `maxItems` (R2.7) |
| `maxItems` | integer | Upper bound on elements for `output: list<T>` (R2.7) |
| `subject` | entity or `{type, by: actor}` | Entity the operation addresses (R1.7), or the entity of the verified principal (R1.8) |
| `precondition` | `{token, version: stored}` | Write precondition: header name (`token`) and stored aggregate version (R4.5) |
| `conditional` | `{token: If-None-Match, version: stored}` | Conditional read answered with 304 when the client holds the current representation (R6) |
| `handler` | `authored` | Generated server adapter dispatches to authored code |
| `description` | CommonMark | What the operation does (K3) |

Paths, parameters, media types, status codes and security come from the referenced OpenAPI operation.

Other profiles add keys to an operation:

| Key | Profile | Meaning |
|---|---|---|
| `list` | query | Makes it a list operation, with pages |
| `errors` | errors | Application and standard error codes it can return |
| `lifecycle`, `idempotency`, `batch` | lifecycle | Whether it creates, updates, deletes or restores, its idempotency keys, and many items in one request |
| `transition`, `from`, `link` | lifecycle | The transition it performs, the states a delete is allowed in, and the link it adds or removes |
| `deleted` | persistence | Reads soft-deleted rows |
| `emits` | events | Events it can emit |
| `principals`, `policy` | auth | Who may call it, and the authored policy |
| `deprecated` | versioning | Since when it is deprecated, when it ends and what succeeds it |

## Capabilities

The baseline reads and validates the referenced OpenAPI operations. R1.2 always applies.

| Identifier | Capability | Prerequisites | Requirements |
|---|---|---|---|
| `rest.model` | wire models and codecs | — | R2.4, R2.5 |
| `rest.client` | HTTP clients | — | R4.1, R4.2, R4.3 |
| `rest.server` | HTTP server adapters | — | R3.3, R3.4, R4.4 |
| `rest.schema.composition` | `oneOf`, `allOf`, `anyOf`, discriminators | — | R2.3 |
| `rest.concurrency` | preconditions and tokens | rest.client or rest.server | R4.5, R4.6 |
| `rest.compatibility` | comparing contract revisions | — | R5.1, R5.2 |
| `rest.conditional-read` | conditional reads, 304 and a client store | rest.client or rest.server | R6.1, R6.2, R6.3 |
| `rest.binary` | binary bodies and `multipart/form-data` | rest.client or rest.server | R7.1, R7.2, R7.3, R7.4 |

## Requirements

### R1. Sources and identity

Examples: scenarios S38, S55, S57, S75, S84, S85 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`invalid/child-parameter-part.yaml`](../../examples/contracts/invalid/child-parameter-part.yaml), [`invalid/child-parameter.yaml`](../../examples/contracts/invalid/child-parameter.yaml), [`invalid/object-parameter.yaml`](../../examples/contracts/invalid/object-parameter.yaml), [`invalid/subject-parameter.yaml`](../../examples/contracts/invalid/subject-parameter.yaml), [`invalid/unmapped-parameter.yaml`](../../examples/contracts/invalid/unmapped-parameter.yaml), [`invalid/wire-parameter.yaml`](../../examples/contracts/invalid/wire-parameter.yaml), [`valid/rest-parameters.yaml`](../../examples/contracts/valid/rest-parameters.yaml), [`valid/starter.yaml`](../../examples/contracts/valid/starter.yaml).

- **R1.1** Operation and schema identities MUST be independent of generated names. Duplicate operation identities and name collisions MUST be rejected.
- **R1.2** A generator MUST reject an operation that uses an unsupported feature affecting correctness, an unresolved reference or a missing capability prerequisite. Documentation-only keywords MAY be ignored.
- **R1.3** Every reference to an external document MUST resolve in a declared, pinned source. A missing reference, unsupported cycle or changed pinned content MUST fail, and a generator MUST NOT fetch or guess a replacement. A `$ref` within a source stays in that document (K1.12).
- **R1.4** A generator MUST document the supported OpenAPI versions, how schema types map to platform types, and how operations are named.
- **R1.5** Every path and query parameter of a referenced OpenAPI operation MUST correspond to a property of the contract, which `parameters` names. A tool MUST reject a contract that breaks one of the requirements R1.5b to R1.5f or R1.5h (`RIALTO-P015`).
- **R1.5a** The requirements R1.5b to R1.5g apply to the path and query parameters of each operation that `rest` refers to, including those its path item declares. An entry of `parameters` holds for every parameter with that name: in the path, in the query, and in each source. They do not apply to a query parameter that `list.wire` names, in the operation itself or in the list it counts (R1.5h). A path parameter with the same name is another parameter, to which they do apply. A header or cookie is never mapped in `parameters`: keys such as `precondition` and `idempotency` name the headers they use.
- **R1.5b** `parameters` MUST map every such parameter.
- **R1.5c** Each key of `parameters` MUST be the name of a path or query parameter of an operation that `rest` refers to. With several sources, one of them having the parameter is enough.
- **R1.5d** Each value of `parameters` MUST be a property path that resolves (C2.1). In an operation with a `subject`, a path parameter maps to a property of the subject. Any other parameter maps to a property of the first of these that has it: the `input`, the `subject`, the `output` (`T` for `list<T>`), the entity of the `transition`, the owner of the `link`. A shape has every property of its source here, also one that it does not select.
- **R1.5e** A property path that continues through a list or set (`lines.id`) MUST end at an identity property of the element. In each source that has the parameter, the parameters MUST together give the whole identity of the element: with the identity `[carrier, zone]`, a parameter for `rates.zone` needs one for `rates.carrier`. They address that one element.
- **R1.5f** The schema of each parameter and the property MUST correspond, as the values of a mapping do (M3.13). A parameter with JSON `content` has the schema of that content.
  - The value goes from the parameter to the property. Where M3.13 asks for a mapping of its own, as for a value object, an entry of `mappings` MUST map the schema of the parameter, or of its elements or values, toward the type in that direction (M4.1). An entry for only the other direction is not enough.
- **R1.5g** Every mapped path parameter is a condition on what the operation addresses. An entity whose property differs from the parameter MUST fail with code `notFound`, also when the other parameters already give its whole identity, as `/games/{gameId}/expansions/{expansionId}` for an expansion of another game. So MUST a path parameter that maps through a list or set and matches no element.
- **R1.5h** `parameters` MUST NOT have a key that names only query parameters of `list.wire`, in the operation itself or in the list it counts. When a path parameter has the same name, the key is allowed and holds for the path parameter alone.
- **R1.6** When the path parameters of an operation that addresses one entity (an update, delete, restore, transition or link, or a GET whose output is that entity; with `subject`, that entity) do not include its whole identity, the properties other than its identity that they map to MUST be a declared unique key (`storage.<type>.unique`, P3.6) (`RIALTO-P030`). Parameters of a parent scope next to the whole identity, as in `/games/{gameId}/expansions/{expansionId}`, need no key. With several `rest` sources, each source's path is checked on its own. This requirement does not apply to a `subject` with `by: actor`, whose identity the verified principal gives (R1.8).
- **R1.7** `subject` names the entity an operation addresses when neither its `input` nor its `output` names it, or when its path parameters map to another entity than the one they carry, such as a count of a parent's children; then the path parameters map to the subject's properties (R1.5d), and it MUST be an entity (`RIALTO-P031`). A delete or restore MUST name its entity, by its `input`, by `subject` or by an `output` that is that entity, so a generator never guesses what it addresses. Its path parameters map to properties of that entity (R1.5d), and R1.6 applies to it.
- **R1.8** `subject: {type, by: actor}` addresses the entity whose identity the verified principal gives, through the same seam as a property with role `actor` (S4.1). The client MUST NOT send that identity: no parameter MUST map to it, and the input MUST NOT carry it, as the subject type itself or as a property that maps to its identity; the type MUST be an entity and the operation MUST require a signed-in user or service (`RIALTO-P034`).

### R2. Schemas and wire representation

Examples: scenarios S01, S02, S03, S06, S26, S27, S73, S84 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`invalid/list-output-items.yaml`](../../examples/contracts/invalid/list-output-items.yaml), [`invalid/list-output-maximum.yaml`](../../examples/contracts/invalid/list-output-maximum.yaml), [`invalid/list-output.yaml`](../../examples/contracts/invalid/list-output.yaml), [`valid/list-output.yaml`](../../examples/contracts/valid/list-output.yaml).

- **R2.1** Whether a property is required MUST stay separate from whether it is nullable, and whether a body is required separate from its properties. The nullable syntax of OpenAPI 3.0 and 3.1 MUST NOT be confused.
- **R2.2** Constraints, `additionalProperties`, `readOnly`, `writeOnly` and defaults MUST be kept for the request or response they apply to. Schema defaults MUST NOT fill absent properties of a partial update.
- **R2.3** A contract union MUST correspond to a `oneOf` with a `discriminator` whose mapping covers every variant. Supported composition MUST keep its validation meaning. Alternatives MUST NOT be flattened into a permissive object or an inferred class hierarchy.
- **R2.4** Codecs MUST distinguish absent from null where the schema allows both, and enforce supported constraints and `additionalProperties`. An invalid value MUST fail, not be truncated, defaulted or dropped. In responses, clients ignore undeclared properties instead (V4.1).
- **R2.5** An unknown value of a closed enum, a numeric overflow or a malformed asserted format MUST fail.
- **R2.6** A generator MUST document which formats are asserted, numeric precision, unknown enum handling and where each constraint is enforced.
- **R2.7** An operation with `output: list<T>` returns a plain list: an array without pages. A tool MUST reject a contract that breaks one of the requirements R2.7a to R2.7d (`RIALTO-P033`).
- **R2.7a** The operation MUST declare `maxItems`. An operation with any other `output`, or none, MUST NOT declare it.
- **R2.7b** The operation MUST NOT declare `list`. A list with pages has `output: T`. R2.7c and R2.7d do not apply to an operation that breaks this requirement.
- **R2.7c** Each operation that `rest` refers to MUST have a success response (2xx). Each success response MUST have a JSON body (`application/json` or a media type that ends in `+json`), and the schema of each JSON body MUST be an array of `T`. The `items` of that array are one of the schemas that a mapping pairs with `T` in that source, whatever the `direction`. When no mapping does, they are an `object` for an entity, a projection, a union, a shape or a value object with properties, and a schema that corresponds to `T` (M3.13) for any other type.
- **R2.7d** `maxItems` MUST NOT be higher than the `maxItems` of that array in the API. It can be lower.
- **R2.7e** A server MUST NOT return more than `maxItems` elements.

### R3. Security

Examples: scenarios S07, S08, S38, S48 of the [Shipment example](../../examples/shipment/README.md#6-scenarios).

- **R3.1** Effective security MUST follow OpenAPI's override, alternative and combination rules. AND MUST NOT become OR, and an operation's override MUST NOT be merged with the document default.
- **R3.2** A generator MUST document the supported security schemes and the seam where authored code validates credentials.
- **R3.3** A server adapter for a secured operation MUST require a security integration. Without one, generation MUST fail rather than allow access.
- **R3.4** A server adapter MUST apply the security integration before dispatching, treat denial as failure, and call authored business policy through a seam. Scopes MUST NOT be treated as the complete authorization.

Sign-in, token verification, principals and policies are defined in the auth profile.

### R4. Clients and server adapters

Examples: scenarios S04, S05, S06, S10, S14, S50, S78 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`valid/starter.yaml`](../../examples/contracts/valid/starter.yaml).

- **R4.1** A client MUST preserve method, path, parameter serialization, body, media type and security. A missing required input MUST fail before the request is sent.
- **R4.2** A client MUST decode responses by status and media type as declared. A response without body MUST NOT become a fabricated object. An undeclared response MUST be a failure.
- **R4.3** A client MUST NOT retry an unsafe operation automatically unless a retry policy is declared. A lost response MUST NOT be reported as a rollback.
- **R4.4** A server adapter MUST dispatch to the declared authored handler and keep the declared mapping of failures to statuses. It MUST NOT expose operations derived from entity fields.
- **R4.5** A declared precondition MUST be sent and checked; a failed precondition MUST NOT lead to an unconditional write or retry. With an idempotency key, a repeat that has a stored result returns that result before the precondition is checked (L3.2).
- **R4.6** A generator MUST document how a stored version becomes a token and back, preserving strong-validator semantics.
- **R4.7** A generator MUST document error mapping and retry defaults.

### R5. Compatibility

Examples: scenarios S67 of the [Shipment example](../../examples/shipment/README.md#6-scenarios).

- **R5.1** A compatibility report MUST name both revisions, the direction, what was compared and what was not.
- **R5.2** A comparison MUST report changes relevant to the direction in operations, requiredness, nullability, parameters, media types, statuses, enums, ranges, security and preconditions. Unsupported features MUST be reported as unverified, not compatible.

### R6. Conditional reads

Examples: scenarios S44 of the [Shipment example](../../examples/shipment/README.md#6-scenarios).

- **R6.1** A `conditional` operation MUST be a GET or HEAD whose OpenAPI operation declares the `If-None-Match` header, an `ETag` on its success response and a 304 response (`RIALTO-P020`). The ETag MUST be a strong validator equal to the token of the write precondition of the same resource (R4.6), so that a representation read can be written back with `If-Match`.
- **R6.2** A server MUST answer a request whose `If-None-Match` matches the current ETag with 304 Not Modified, without a body and with the ETag ([RFC 9110](https://www.rfc-editor.org/rfc/rfc9110) §13.1.2, §15.4.5). It MUST authorize the request first, as for a 200, so a 304 never tells an unauthorized caller that the resource exists.
- **R6.3** On 304 a client MUST return the representation it stored with that ETag. It MUST keep stored representations apart per principal and tenant (S4.2), and MUST NOT send an `If-None-Match` for a representation it no longer has.
- **R6.4** A generator MUST document where a client keeps representations and for how long.

### R7. Binary content

Examples: scenarios S45, S46, S47 of the [Shipment example](../../examples/shipment/README.md#6-scenarios); test contracts [`invalid/binary-in-list.yaml`](../../examples/contracts/invalid/binary-in-list.yaml), [`invalid/binary-max-size.yaml`](../../examples/contracts/invalid/binary-max-size.yaml).

- **R7.1** An operation MUST carry a `binary` ([contract](../contract.md#types)) either as its whole request or response body, whose input or output is then a `binary` property of a shape with no other properties and whose OpenAPI media type is not JSON, or as a part of `multipart/form-data`, whose input shape has one property per part (`RIALTO-P021`).
- **R7.2** A server MUST reject a body or part larger than its `maxSize` with `payload-too-large` (code `maxSize`) without receiving it completely, and one whose media type is not in its `mediaTypes` with `unsupported-media-type` (code `mediaType`). The media type MUST be the declared `Content-Type` of the body or part, checked against the content where the generator documents how; a file name or extension MUST NOT decide it.
- **R7.3** A server MUST pass received binary content through the declared content check (`storage.<type>.blobs.<property>.check`, persistence) before storing it.
- **R7.4** A client MUST stream a download to the caller instead of holding it in memory, MUST report the progress of an upload, and MUST let the caller cancel either.
- **R7.5** A generator MUST document where received binary content is kept until it is stored or rejected, and how it enforces `maxSize`.

## Rationale

- **OpenAPI stays authoritative for the wire.** It already describes HTTP precisely and has broad tooling. The contract only links operations to types and adds preconditions.
- **Explicit parameter correspondence (R1.5).** Path and query parameter names such as `shipmentId` belong to the URL design, not the domain; mapping them explicitly avoids guessing by name or position. An older API version may lack a parameter that a newer one added, so a key needs to exist in one of them (R1.5c).
- **A parameter has the type of its property (R1.5f).** A parameter and a property in JSON are the same value, written differently. One table for both (M3.13) means that `/orders/{orderId}` with a number never silently addresses an order by a `uuid`.
- **An object as parameter maps toward the contract (R1.5f).** A server reads the parameter and fills the property, so that direction always has to exist. Without it, a property with another name on each side is lost unnoticed. The other direction is only for a client that works with the type of the contract, and a contract declares it with `direction: both`.
- **A parameter of a page maps to no property (R1.5h).** With `{limit: size}`, a reader expects a filter on the size, while `limit` is the length of the page. Ignoring the key would hide that mistake, and also a path that does not exist.
- **The input comes before the subject (R1.5d).** A query parameter usually says what to look for, which is what the `input` describes. A fixed order gives every generator the same property when two types have one with that name.
- **An empty plain list is an empty array (R2.7c).** A `204` next to a `200` would be a second way to say that nothing was found, and a client would have to read both.
- **A plain list is bounded (R2.7).** Without pages, `maxItems` is all that keeps a response from growing with the table. A higher maximum than the API declares would promise elements that the response cannot hold (R2.7d).
- **Required and nullable are separate (R2.1).** `{}` and `{"note": null}` mean different things in a partial update.
- **No permissive fallback for security (R3.3).** A server adapter that compiles without security integration is an open endpoint.
- **Scopes are not authorization (R3.4).** `shipments:write` says the client may edit shipments, not that this user may edit this shipment.
- **No automatic retry of unsafe operations (R4.3).** A lost response does not mean the server did nothing; retrying a POST can approve twice.
- **Conditional reads by ETag only (R6).** An ETag is exact and is already the write token, so a representation read with it can be edited without another request. `If-Modified-Since` has the resolution of a second and misses two writes within one; it adds a second validator without adding certainty.
- **Binary content is not JSON (R7).** Base64 in JSON (`bytes`) grows a file by a third and must be held whole; a `binary` streams as a body or a multipart part, so a size limit can stop it early. Resumable uploads are left to a later version.
- **No conditional lists.** A page has no stable version: an insert elsewhere shifts it, and a cursor already binds it to its query. Lists stay unconditional in this version.
- **Compatibility depends on direction (R5).** Adding a response value can break old clients and still be safe for old servers. There is no universal "adding a field is safe" rule.
