# Shipment: one example across the profiles

Status: informative worked example · Specification 1.0.0-rc.1.

One application, covering shipment creation, routing, approval, cancellation and carrier administration, traced through all eleven profiles: [domain](../../spec/profiles/domain.md), REST, [mapping](../../spec/profiles/mapping.md), persistence, query, errors, lifecycle, versioning, events, auth and presentation.

Files:

- [shipment.rialto.yaml](shipment.rialto.yaml): the Rialto contract, covering all profiles.
- [split/](split/shipment.rialto.yaml): the same contract over several files, a root and one fragment per concern; bundled, it is `shipment.rialto.yaml` ([contract over several files](../../spec/contract.md#contract-over-several-files)).
- [openapi.json](openapi.json): current v2 wire format (OpenAPI 3.1).
- [openapi-v1.json](openapi-v1.json): deprecated v1 wire format, with successor `api` and a sunset date.
- [schema.sql](schema.sql): the PostgreSQL schema, referenced by the contract.
- [asyncapi.json](asyncapi.json): the event channels (AsyncAPI 3.0, Kafka), referenced by the contract.

## 1. Domain and application behavior

All domain types, invariants and the approval use case are handwritten.

| Concept | Meaning |
|---|---|
| `Shipment` | entity and aggregate root, declared by the application |
| `Shipment.id` | `ShipmentId`, a value object wrapping a UUID; the logical identity, not the storage key |
| `Shipment.note` | nullable string, at most 280 characters in the domain and note edit; creation narrows this to 200 |
| `Shipment.expectedDelivery` | nullable `date`: a calendar day without time zone, `2026-11-04` on the wire, `DATE` in storage |
| `Shipment.destination` | `Address` value object; authored invariant: street and city not blank |
| `Shipment.state` | `draft`, `approved` or `rejected`; only the declared transitions `approve` (draft → approved) and `reject` (draft → rejected) change it (lifecycle L5). `approve` also records `approvedAt` (the time of the write) and `approvedBy` (the verified actor) in the same write (L5.7) |
| `Shipment.lines` | owned collection of at most 100 `ShipmentLine`, each with its own UUID and a positive quantity |
| `Shipment.warehouse` | optional reference to an independently owned `Warehouse` |
| expected and stored version | concurrency metadata, passed as explicit adapter input; not an identity |
| `ShipmentSummary` | read-only projection, sourced from `Shipment` |

The selected shapes (lifecycle):

- `CreateShipment` takes note, destination, the warehouse by identity and the lines as nested `CreateShipmentLine` commands; identities come from application providers.
- `PatchShipmentNote` holds only the note and is applied as JSON Merge Patch (RFC 7396). Route identity, actor and expected version are separate inputs.
- `approveShipment` is a named action without a body, not an update of arbitrary state.
- `DecideShipment` holds only the optional `rejectionReason`; `decideShipment` reads the decision, `approve` or `reject`, from `/decision` in the body and performs that rule (L5.6).

Neither implements a use case. The approval use case checks the actor's permission and that there is at least one line; the draft state is the transition's, checked in the same atomic condition as the expected version. It runs in the transaction the application chooses. Setting `state` in the PATCH body is impossible, and a failed approval is a business outcome, not a mapper fallback.

## 2. REST contract

The contract uses JSON, UUID identifiers and closed request objects (unknown properties are rejected). The contract lists v2 as source `api`, version 2.0.0, status `current`. Source `apiV1` is version 1.0.0, deprecated on 2026-11-01 until its 2027-11-01 sunset, with `api` as successor (versioning).

The current OpenAPI source uses `https://api.example.invalid/v2`; the deprecated v1 source
uses `https://api.example.invalid/v1`. Each source is served under its own base path, for example
`GET /v1/shipments/{shipmentId}` and `GET /v2/shipments/{shipmentId}`.

| Operation | Request | Success | Failures |
|---|---|---|---|
| `listShipments` | `GET /v2/shipments?filter&sort&limit&cursor` | 200 page of ShipmentSummary | 400, 401, 403 |
| `countShipments` | `GET /v2/shipments/count?filter&state` | 200 `{count}` | 400, 401, 403 |
| `createShipment` | `POST /v2/shipments`, optional Idempotency-Key, JSON body | 201 Shipment with `Location` and ETag | 400, 401, 403, 409, 422 |
| `deleteShipment` | `DELETE /v2/shipments/{shipmentId}`, If-Match; only a draft | 204 | 400, 401, 403, 404, 409, 412, 428 |
| `getShipment` | `GET /v2/shipments/{shipmentId}`, conditional (`If-None-Match`) | 200 Shipment with ETag, or 304 | 401, 403, 404 |
| `patchShipmentNote` | `PATCH /v2/shipments/{shipmentId}`, If-Match, JSON body | 200 updated Shipment with ETag | 400, 401, 403, 404, 412, 428 |
| `approveShipment` | `POST /v2/shipments/{shipmentId}/approval`, If-Match, no body | 200 approved Shipment with ETag | 400, 401, 403, 404, 409, 412, 428 |
| `decideShipment` | `POST /v2/shipments/{shipmentId}/decision`, If-Match, `{"decision": "approve" \| "reject", "rejectionReason"}` | 200 approved or rejected Shipment with ETag | 400, 401, 403, 404, 409, 412, 428 |
| `uploadDeliveryProof` | `PUT /v2/shipments/{shipmentId}/proof`, `multipart/form-data` with the part `file` | 204 | 400, 401, 403, 404, 413, 415 |
| `getDeliveryProof` | `GET /v2/shipments/{shipmentId}/proof` | 200 the JPEG or PDF, streamed | 401, 403, 404 |
| `getShipmentScan` | `GET /v2/shipments/{shipmentId}/scans/{scanId}` | 200 TrackingScan | 401, 403, 404 |
| `listSavedSearches` | `GET /v2/saved-searches` | 200 array of at most 50 SavedSearch | 401, 403 |
| `createSavedSearch` | `POST /v2/saved-searches`, JSON body | 201 SavedSearch with `Location` | 400, 401, 403 |
| `deleteSavedSearch` | `DELETE /v2/saved-searches/{savedSearchId}` | 204 | 401, 403, 404 |

**Saved searches.** `SavedSearch` is a shipment list filter (an RSQL text, as `listShipments` takes it) that a user saved under a name. Its storage has two scope entries, the tenant and the owner (persistence, P6.11): every read and delete is limited to the rows of the verified tenant and user, and creation writes both, so no request names the owner. `owner` shows it read only. `listSavedSearches` returns a bare array of at most 50 rather than a page: a user keeps a handful, and the list needs no filter or sort of its own.

**Proof of delivery.** `DeliveryProof` keeps a photo or signed PDF of at most 10 MB per shipment. The content is a `binary` ([contract](../../spec/contract.md#types)): it is never JSON, and it is kept in the authored blob store `proofs`, with its key, media type, size and SHA-256 in the row (persistence, P7). An upload passes the authored content check first. The view `ShipmentProof` is the upload form.

**Security.** Read, write and approve each need their own scope (auth). The web app signs users in with the authorization code flow and PKCE; the warehouse integration uses client credentials. The warehouse integration also sends its warehouse key in the `X-Warehouse-Key` header; the authored lookup `WarehouseKeys` turns it into a service with its scopes, and creation needs it together with OAuth write (S6). Approval is only for users, not services, and the authored policy `canApproveShipment` decides whether this user may approve this shipment. The actor recorded with a change comes from the verified token. The provider URLs point to `example.invalid`; nothing is contacted.

**PATCH body.** The body is required; `note` in it is optional and nullable. The operation defines three cases:

| Body | Meaning |
|---|---|
| `{}` | leave the note unchanged |
| `{"note": null}` | clear the note |
| `{"note": "Gate B"}` | set the note |

This is the operation's own definition; JSON Merge Patch is not implied by the PATCH method. Unknown properties such as `state` are rejected. Lines, packages and tag links can be changed through the separate `patchShipmentContents` operation; the note PATCH remains restricted to note.

**ETag.** The token is one quoted strong ETag such as `"7"`. This operation rejects weak, wildcard and list values; that is a restriction of this API, not of HTTP.

| If-Match | Result |
|---|---|
| missing | 428 |
| invalid syntax or weak | 400 |
| stale | 412 |

The ETag covers the complete Shipment response, including lines and destination. The application increments the version on every change to that representation, including changes to lines, and serializes it deterministically. The approval resource shares its token with the detail resource; in general, tokens are not portable between resources. A deployment that adds representation variants must keep strong validators correct, for example with distinct tokens. Rialto never assumes that an integer version is a valid strong ETag.

## 3. Representation correspondence

| Concept | REST | Domain and application | Storage |
|---|---|---|---|
| identity | `shipmentId`, `Shipment.id` as UUID text | `ShipmentId(UUID)` | `public_id`; `storage_id` stays internal |
| note | always present in responses, nullable; optional in requests | nullable value; presence-aware in `PatchShipmentNote` | `delivery_note`, nullable |
| destination | nested `Address` with street and city | authored `Address` constructor and invariants | `destination_street`, `destination_city` |
| state | closed string enum | authored enum; transition in the use case | `state` with a check constraint |
| lines | read-only; id and quantity, in the order sent | owned `ShipmentLine` collection | `shipment_line` with parent storage key and a `position` |
| concurrency | ETag in responses, If-Match in requests | expected version input | `version` in an atomic predicate |
| actor | verified security context | `approvedBy`, set by the transition `approve` (`sets: actor`) | `approved_by`, never caller-supplied |

The mapper transforms data only. It does not authenticate, open transactions or approve. UUID, enum and `Address` conversions use supported conversions or authored seams. Parsing the If-Match header into a version is explicit HTTP adapter code, not a guessed DTO mapping. The body mapper covers only the body; version and actor come from the composed operation that supplies them.

## 4. Persistence and transactions

The adapter maps the logical ID to `public_id` and uses `storage_id` for joins. The schema is input; Rialto does not generate migrations.

**Note update with expected version 7.** Conceptually:

```sql
UPDATE shipment SET delivery_note = ?, version = version + 1
WHERE public_id = ? AND version = 7
```

When no row matches, the result is a failure, never a retry without the condition. When the note is omitted, the use case checks the precondition inside the transaction against a stable snapshot and returns the current representation without changing the version.

**Relationships.** Warehouse is a reference: removing the link never deletes the warehouse. Lines are owned because domain and persistence metadata say so, not because of the foreign key. Lines and packages keep the order the client sent in a `position` column (`order: position`); tags read by name and scans by time (`orderBy`), whatever order was sent. An internal operation that reconciles lines by identity validates membership and duplicates, runs in one transaction and increments the shipment version; it is exposed through `patchShipmentContents`, separately from the note PATCH.

**Failures.** All failures are problem details (errors profile) with the code in a `code` member and field errors as `{pointer, code, detail}`. A missing row gives 404 `notFound`, a stale version 412 `versionMismatch`, a missing If-Match 428 `preconditionRequired`, a second approval 409 `invalidTransition`, and the declared application code `noLines` 409. P5.9 would allow a generator to combine missing and stale; this example keeps them apart. A race never results in an unconditional write.

## 5. User interface

**Shipment list.** `listShipments` is a list operation: clients may filter on `state` (`eq`, `ne`, `in`, `out`), `note` (`eq`, `ne`, `ilike`), `expectedDelivery` (a `date`: `eq`, `ge`, `lt`) and `createdAt` (an `instant`: `ge`, `lt`), sort on `id` and `state`, and page with cursors of 20 items (at most 100). `id` is the tiebreaker. The generated list view offers a state filter, a note search and ranges of days for the expected delivery and the creation time (from the declared `ge` and `lt`), keeps filter and sort in the URL but never the cursor, and refreshes the count when the filter changes. The query also allows `like` on note; the list view does not offer it.

```text
GET /v2/shipments?filter=state=in=(draft,approved);note=ilike='%25gate%25'&sort=state:desc
```

**Detail view.** The generated detail view loads `getShipment`, keeps the ETag and shows loading, failure or success.

**Note editor.** Tracks the initial and the edited value and submits only a change. On 412 the draft is kept. Hiding the field keeps the draft too; clear-on-hide is not selected.

**Approve action.** Calls `approveShipment`, asks for confirmation and blocks repeated clicks while pending. The button is disabled for a shipment that is not in draft, as the transition starts from draft (L5.5), but the server decides. On success the response and the new ETag update the view; a later failed reload does not turn the approval into a failure. An uncertain response never triggers an automatic retry of the POST.

**Menu, tabs, links and choices.** The menu has one entry, the shipment list, with the number of shipments from `countShipments` as its badge; it is also the home view. A row of the list opens the detail view. The detail view has a tab with the lines of the shipment, loaded as one array from `getShipmentLines`, where each line can be removed with `removeShipmentLine` after a confirmation. The warehouse shows as a link to `WarehouseDetail`; editing it offers the warehouses of `suggestWarehouses` by name, and sends the identity of the chosen one in `patchShipmentContents`.

**Seams.** Described as concepts, not as Flutter APIs:

| Slot or replacement | Typed context | Authored responsibility |
|---|---|---|
| header | current Shipment, load state | title and summary |
| actions | Shipment, action callbacks, pending and error state | approval with confirmation and status |
| content | Shipment, typed note edit controller | detail and form layout |
| aside | read-only `ShipmentLine` collection | custom line display |
| custom note field | nullable string with change, error and enabled state | keeps field binding, validation and accessibility |
| whole detail screen | route identity; takes over loading, editing and actions | replaces the generated screen |

A slot or field with the wrong type fails generation. Custom components and replaced screens are handwritten and survive regeneration. Controllers, widgets and navigation come from the generator and its runtime libraries.

**Events.** A successful approval emits `ShipmentApproved` as a CloudEvent on the `shipment-events` channel, with the shipment identity as subject (events). The event is stored with the approval in one transaction and published afterwards. The authored `notifyWarehouse` handler receives the events of one shipment in order; after five failed attempts an event goes to `shipment-events.dead-letter`. Browsers and apps receive the same event over Server-Sent Events at `/streams/shipments`, resumable for an hour; the detail and list views reload when it arrives.


**Conformance levels.** Shipment uses more than any conformance level holds, on purpose: a server generator for all of it needs Backend plus capabilities such as `lifecycle.transition`, `rest.binary` and `events.consume`, and an app generator Client plus capabilities such as `presentation.live` and `rest.conditional-read`. A team can start smaller: the [test contracts](../contracts/README.md#running-the-test-contracts) of a level show what that level covers.
## 6. Scenarios

Each scenario starts from a draft shipment at version 7 with one line and an actor who has all scopes. Server expectations for a missing header refer to raw requests that bypass the generated client's checks.

| Scenario | Expected behavior | Requirements |
|---|---|---|
| S01 read | logical ID, Address and lines decoded; version carried as ETag; storage key not exposed | D2.3, R2.4, M2.3, P2.1, U5.1 |
| S02 omitted patch | body present, note absent everywhere; stored note and version unchanged | R2.1, M3.2, D4.5, P3.2, U2.2 |
| S03 clear note | explicit null survives every mapping; column cleared; version incremented | R2.4, M3.2, D4.5, P3.2 |
| S04 set note | valid string kept; atomic write returns the next ETag | R4.1, M2.3, P5.6, R4.5 |
| S05 stale edit | 412; nothing changed; UI keeps the draft and offers reload | P5.8, R4.5, U2.7 |
| S06 state in patch | closed body rejects `state`; no accidental transition | R2.4, D4.1, R4.4 |
| S07 approval | authored policy decides; conditional transition; UI reports success | D3.2, C4.3, R3.4, P5.6, U3.1 |
| S08 approval denied | no permission: 403; no lines: 409 `noLines`; already approved: 409 `invalidTransition`; nothing changed | R3.4, U3.7, E1.1, E2.4 |
| S09 hidden field | edited note stays a draft; no implicit null is sent | U2.5, C3.5 |
| S10 lost response | client cannot know the result; no automatic retry and no rollback claim | R4.3, U3.8 |
| S11 storage mismatch | a 120-character column cannot hold the contract's 280 characters; correspondence rejected | C5.3, P1.2, M3.3 |
| S12 slot mismatch | custom note field expects an integer instead of a nullable string | Generation fails, or compiling the app does, through the typed seam of the field; it never runs (U4.2) |
| S13 authored invariant | an Address of only spaces passes `minLength` but fails the authored invariant; 400 with a field error `blank` at `#/destination/street`, no Address constructed | D3.2, D4.3, M3.6, E1.4 |
| S14 missing or weak token | missing header: the client fails before sending, a raw request gets 428; weak token: 400 | R4.1, R4.6 |
| S15 list | `state==draft`, sorted by state: drafts only, ordered by state then id; `nextCursor` set when more exist | Q2.1, Q3.1, Q4.2, M2.3, P2.1 |
| S16 next page | `cursor` from S15 with `filter=state==approved`: 400 `invalidCursor` at `cursor`: the filter differs from the cursor's | Q4.1, Q6.1 |
| S17 undeclared field | `filter=destination.city==X`: 400 `invalidQuery` at `filter`; storage not queried | Q2.2, Q6.1 |
| S18 create | lines `[{quantity: 2}]`, existing warehouse: 201 with `Location` and `ETag: "1"`; ids generated | L3.1, L3.5, L1.2 |
| S19 repeated create | same Idempotency-Key and body after a lost response: the same 201, no second shipment; same key, other body: 422 `idempotencyKeyReused` | L3.2 |
| S20 delete | current ETag: 204, shipment and its lines removed; again: 404 `notFound` | L3.3, L3.4, P4.9 |
| S21 approval event | approval commits: one `ShipmentApproved` with subject = shipment id and `time` = commit time; approval rejected with 409: no event. The rule `approve` declares the event, so `approveShipment` and an approving `decideShipment` emit it once each, and a rejecting `decideShipment` emits none | A2.1, A2.2, A2.4, L5.10 |
| S22 failing handler | `notifyWarehouse` fails five times: the event is in the dead-letter channel with its original `id`; later events of the same shipment wait until then | A3.2, A3.3 |
| S23 live view | user A approves while user B has the detail open: B's view reloads; if B is editing the note, the draft stays and B sees that newer data exists | A5.1, U7.1 |
| S24 reconnect | B's connection drops for two hours: on reconnect the server sends `rialto.stream.reset`, B's views reload | A5.2, U7.2 |
| S25 service approves | `warehouseSync` token with `shipments:approve` calls approve: 403, services may not approve | S3.3 |
| S26 actor | approval by user U: the stored approver is U from `sub`; an `approvedBy` in the body is rejected as unknown | S4.1, R2.4 |

### More scenarios

These scenarios exercise the remaining parts of the profiles in the same application.

| Scenario | Contract and source location | Expected behavior and requirements |
|---|---|---|
| S27 recipients | `types.Recipient`, `PersonRecipient`, `CompanyRecipient`; both OpenAPI `Recipient` schemas and mappings | `kind: person` or `kind: company` selects exactly one value variant; unknown kinds fail; `oneOf` and discriminator mappings cover both (K2.8, D2.6, R2.3, M3.10). |
| S28 priority | `Priority`, `Shipment.priority`, `WarehouseService` mapping | Decode defaults to `standard`; unknown priority strings survive as extensible values. Partner `NORMAL` and `RUSH` map to `standard` and `express`, with `standard` fallback for legacy values. `Status` remains closed with only draft, approved and rejected (K2.7, C3.4, M3.5). |
| S29 scoped constraints | `CreateShipment.note`, `PatchShipmentNote.partial` | A 201-character note is valid domain state but rejected on creation; a partial note update preserves all three presence states (D3.5, D4.5). |
| S30 supplied values | `CreateShipment`, the transition `approve`; `storage.Shipment.generated` | Identities use application providers; `createdAt` comes from storage; `label` and initial null approver are derived. Approval records the verified principal as `approvedBy`. Business default state is draft (D4.2, L1.1, L3.5, P2.6, S4.1). |
| S31 carrier administration | `Carrier`, `ReplaceCarrier`, `replaceCarrier`; PUT `/v2/carriers/{carrierId}` | Full replacement requires name; omitted nullable contact becomes null. The id comes from the path. Carrier deletion uses a timestamp marker, normal reads exclude marked rows, restore explicitly clears it (L1.4, L2.4, P6.1, P6.3). |
| S32 carrier rates | `CarrierRate`, `storage.CarrierRate`, `schema.sql` | Both carrier id and zone identify a rate; neither alone is unique (D2.2, P2.2). |
| S33 batch creation | `createShipments`, POST `/v2/shipments/batch`, `ShipmentBatchInput` / `ShipmentBatchResult` | Service-only, non-atomic, at most 50 items; ordered results contain either a value or a problem. A blank street fails only its item, with a pointer relative to that item; other items commit. `maxItems` rejects oversize batches (L4.1, L4.2, L4.4, E2.7). |
| S34 links and children | `PatchShipmentContents`; `storage.Shipment.children` and `links` | Lines reconcile by identity; `{"lines": null}` fails as `validation` at `/lines`: the lines are never null, so the schema does not admit null either. Packages explicitly replace all. Tags are set by identity through `shipment_tag`; removing a tag link never deletes the tag. Tracking scans use read-only `{ownerKey}` and are excluded from commands (L1.2, L2.2, L2.3, M3.4, M3.12, P4.5, P4.6, P4.7, P4.12). |
| S35 customs and equipment | `customsDeclaration`, `HandlingUnit`; corresponding storage and SQL | The to-one customs child is inserted before its owner; its presence restricts owner deletion. Handling units are an entity union of pallet and container, stored in one table with a kind discriminator (P4.4, P2.10). Recipient is a value union embedded as JSON in its owner, with no independent lifecycle (D2.4). |
| S36 tenant and retries | `auth.claims`, `storage.Shipment.scope` and `retry` | Tenant comes from verified `tenant_id`, missing tenant denies access. Queries AND tenant with caller filters. At most three attempts assume idempotent storage work; authored side effects are never replayed (S4.2, P5.10, P5.11, P6.4, Q6.2). |
| S37 local and offset search | `localShipmentSearch`, `listCarriers`, `ShipmentCity` | Local search has no `rest` and no `wire`, resolves city through `destination.city`, offers `gt`, `ge`, `lt` and `le` on createdAt and limits depth. Carrier REST search uses offset, JSON:API sort and inline total. The map projection reads city without gaining writes (Q1.1, Q1.6, Q2.2, Q4.4, Q5.1, D2.5). |
| S38 security and parameters | both OpenAPI sources; `countShipments.parameters`; `auth` | Count takes the list's `filter` unchanged (Q5.2); its own non-list `state` query maps to state. Every v1 path and query parameter is mapped. Creation allows (OAuth write AND warehouse key) OR OAuth approve. Warehouse sync uses the declared clientCredentials flow; creation allows users and services, batch and PUT require services (R1.5, R3.1, S3.3, Q5.2). |
| S39 mapping seams | per-source `Shipment` mappings | v2 `deliveryNote` renames to note; timestamps use parse and format converters. Label and legacy reference use authored custom seams. A null service-code array fails as `validation`: the service codes are never null, so the schema does not admit null either, and duplicate set entries keep the first. Ignoring legacy reference in the forward direction does not supply a target value (M2.2, M2.4, M2.5, M3.4, M3.9, M3.12, M4.3, M4.5). |
| S40 API migration | `sources.apiV1`, `sources.api`; separate mappings; `patchShipmentNote.deprecated` | Both versions map to one domain, which has grown since v1. V1 lacks `priority`, so inbound conversion supplies standard through a custom seam and outbound conversion ignores priority. V1 also lacks `approvedAt` and `rejectionReason` of a shipment and `deletedAt` of a carrier. Each v1 mapping lists them under `ignore`, so the contract shows what a v1 client does not get (M2.11). Note PATCH is deprecated since 2026-11-05 in favor of contents editing, with OpenAPI `deprecated: true` and a sunset (V1.4, V2.2). |
| S41 application errors | `errors.types` and `codes`, operation error lists | Category URIs distinguish failure classes; missing shipment=404, approval denied=403, quota=429, warehouse unavailable=503, invalid recipient=422. Every code has a description and a declaring operation; blank is used by creation and batch (E1.1, E1.2, E2.2). |
| S42 cancellation | `ShipmentCancelled`, `cancelShipment`; AsyncAPI cancellation channel | Cancellation emits binary CloudEvents on Kafka, with explicit headers and data, independently of the closed approval status. An idempotent consumer tolerates redelivery. The websocket stream uses structured CloudEvents, `lastEventId` resume, wss, and an hour replay window. Stream and broker operations declare OAuth security and scopes (A1.2, A2.4, A3.1, A5.2, A5.3). |
| S43 filter values | `expectedDelivery=ge=2026-11-01;createdAt=lt=2026-12-01T00:00:00Z` | Only shipments expected from 1 November and created before December, both bounds compared as their type. `expectedDelivery=ge=2026-11-01T00:00:00Z`, a point in time for a date: 400 `invalidQuery` at `filter`, never converted (Q2.2, Q2.5, Q6.1). |
| S44 conditional read | `getShipment` with `If-None-Match` | The ETag of a read sent back gives 304 without a body, with the same ETag; the client shows the representation it kept. After `patchShipmentNote` the same request gives 200 with the next ETag. A caller without access gets 403 or 404 as for a plain read, never 304 (R6.1, R6.2, R6.3). |
| S45 proof too large | `uploadDeliveryProof` with a part of 11 MB | 413 `maxSize`, stopped before the whole part arrived; nothing stored, no row (R7.2, P7.2) |
| S46 proof of another type | `uploadDeliveryProof` with a part declared `image/png`, or a PDF named `proof.jpg` | 415 `mediaType` for the PNG; the PDF is stored as `application/pdf`, whatever its name (R7.2) |
| S47 proof download | `getDeliveryProof` after an upload | 200 with the stored media type and the same bytes (SHA-256 as in the row), streamed; the client reports progress of the upload and can cancel it (R7.4, U2.10) |
| S48 warehouse key | `createShipment` with a `warehouseSync` token with `shipments:write` and a known `X-Warehouse-Key` | 201; the caller is the service the token names, the key only has to be valid. The same token without the key gives 403, as R3.1 needs both (S6.2, S6.3, R3.1) |
| S49 unknown warehouse key | `createShipment` with `shipments:write` and an unknown `X-Warehouse-Key` | 401 `authentication`; the key is in no log line and not in the problem (S6.2) |
| S50 second approval | `approveShipment` on an approved shipment, with its current ETag | 409 `invalidTransition`; nothing changed, the version stays, and no `ShipmentApproved` is published. With the ETag from before the first approval it is 412 `versionMismatch` instead: the version is checked first (L5.2, L5.4, R4.5) |
| S51 approve follows the state | the detail view of a draft and of an approved shipment; another user approves the draft first | The approve action is enabled for the draft and disabled once approved. When the other user was first, the 409 `invalidTransition` makes the view reload and show `approved` (L5.5, U3.6) |
| S52 repeated contents edit | `patchShipmentContents` with an `Idempotency-Key`, repeated with the same key and body after a lost response | the same 200 with the same ETag; the version went up once. The same key with another body: 422 `idempotencyKeyReused`; while the first is still running: 409 `idempotencyKeyInUse` (L3.2, L3.6) |
| S53 recipient fixed | `Shipment.recipient` is `immutable` | No update command carries the recipient (P028), and no update writes its column; a contents PATCH that sends one fails as an unknown property (L1.6) |
| S54 tag one at a time | `addShipmentTag` and `removeShipmentTag` on `PUT`/`DELETE /shipments/{shipmentId}/tags/{tagId}` | 204 and the tag is linked; again: 204, nothing changes. An unknown tag on add: 409 `reference`. Remove: 204, the tag itself stays; removing it again: 204. Each change increases the shipment's version (L6.1–L6.3) |
| S55 carrier by name | `getCarrierByName` on `/carriers/by-name/{name}`; `storage.Carrier.unique` | 200 with the carrier of that name, 404 for an unknown name. A `replaceCarrier` that takes the name of another carrier: 409 `unique` with a field error at `#/name` (R1.6, P3.6) |
| S56 carrier soft delete | `deleteCarrier` on `DELETE /carriers/{carrierId}`; `storage.Carrier.delete: {soft: deleted_at, restore: true}` | 204; the row stays with `deleted_at` set. `getCarrierByName` then gives 404 and `listCarriers` leaves it out; deleting it again gives 404 `notFound` (L3.3, P6.1, P6.3) |
| S57 carrier history and restore | `deleteCarrier` records `deleted_by`; `getCarrier` declares `deleted: include`; `restoreCarrier` (`lifecycle: restore`, `subject: Carrier`) | After a delete, `getCarrier` still gives 200 with `deletedAt` set, while `getCarrierByName` and `listCarriers` hide it; `deleted_by` holds the deleting service. `restoreCarrier`: 200 with `deletedAt` null and `deleted_by` cleared; again: 200, nothing changes; an unknown carrier: 404 `notFound` (P6.3, P6.10, L3.7, R1.7) |
| S58 descriptions | `Shipment.note` has a `description`; a copy of the contract without any description | The generated note property carries "Free note for the driver." as its documentation comment; the copy generates the same code apart from comments (K3.1, K3.2) |
| S59 one Shipment, two schemas | `apiV1` and `api` both have a schema `Shipment` | They map to the one contract type `Shipment` through their own mappings and stay two distinct models with their own names; the v2 field `deliveryNote` maps to the contract property `note`, so the property keeps its identity whatever the field is called (C2.1, C2.2, D1.1, D1.4) |
| S60 field error without a field | the note edit gets a 400 with a field error at `#/recipient/kind` | The view shows it as a general error, with the message of its code, because no field of the form has that location (E4.1, E4.2) |
| S61 event migration | `examples/compat/event-migration` | Publishing `com.example.thing.approved.v2` next to the unchanged `.v1` is compatible; consumers of `.v1` keep working (A4.1) |
| S62 mapping failure | a v1 shipment whose `createdAt` cannot be parsed | The mapping fails with the mapping, its direction and the path `createdAt`, without the whole body and without a half-built shipment (M5.2) |
| S63 refresh after 401 | an access token that the server rejects with 401 | The client refreshes once and repeats the request once; when the repeat gets 401 too, the call fails as `authentication` without a further attempt (S2.3) |
| S64 access denied | carol (only `shipments:read`) opens the detail view, whose approve action needs `shipments:approve` | The route says access is denied and sends no request; a signed-out user is offered sign-in instead (S5.1) |
| S65 view operations | `ShipmentDetail`: load `getShipment`, the note edit on `patchShipmentNote`, the approve action on `approveShipment` | Every load, submit and action is a declared operation; a field whose path does not resolve in the request body, or whose loaded type differs from the sent one, fails generation (U1.1, U1.3) |
| S66 list state | `ShipmentList` on page 3 with a filter on `state`; the user changes the filter | The list starts again at the first page and drops the cursors of the old query; the URL holds filter and sort, never a cursor (U6.2, U6.3) |
| S67 contract diff | `examples/compat/breaking` and `examples/compat/required-input` | The report names both contracts and versions, the direction and what was not compared; dropping a property of an event's data and making an input property required are incompatible, so 1.0.0 → 1.1.0 is refused (V3.1, V3.2, V3.3, R5.1) |
| S68 tolerant client | a v2 response with a property the client's source does not declare, and an unknown member of the extensible `Priority` | The client ignores the property and keeps the member as it came; an unknown response header changes nothing (V4.1, V4.2) |
| S69 regeneration keeps authored code | regenerating Shipment after a change; an authored handler in the output root; a manifest entry outside it | The authored `ShipmentOperations` stays; only owned files are replaced or removed; an output path outside the root is refused before anything is written (C1.2, C1.5, C1.7) |
| S70 stable output | generating Shipment twice with the same contract and options | The same owned files with the same bytes (C6.1, C6.2) |
| S71 export round trip | exporting the contract from the code generated for Shipment | The exported contract has the same meaning as `shipment.rialto.yaml` (C8.1, C8.2) |
| S72 unsupported capability | a contract with `as: [identity, command]` (L1.7) for a generator that does not implement `lifecycle.reference-or-create` | Generation fails with `RIALTO-G002` before writing; the generator does not fall back to `as: identity` (K1.4, C8.3) |
| S73 carrier suggestions | `suggestCarriers` on `GET /carriers/suggestions?q=` with `output: list<Carrier>` and `maxItems: 10` | 200 with a bare array of at most ten carriers whose name starts with `q`, never paged; deleted carriers are left out (R2.7, P6.3) |
| S74 own saved searches | `listSavedSearches`, `createSavedSearch` and `deleteSavedSearch`; `storage.SavedSearch.scope` with `tenant_id` from the tenant and `owner_id` from the actor | alice and bob of one tenant each save a search: each lists only their own. `deleteSavedSearch` by bob on alice's search: 404 `notFound`, and it stays; a user of another tenant sees neither. A `createSavedSearch` with an `owner` in the body fails as an unknown property; the owner is always the signed-in user (P6.4, P6.11, S4.1, S4.2) |
| S75 scan of another shipment | `getShipmentScan` on `GET /shipments/{shipmentId}/scans/{scanId}` with `subject: Shipment` and `scanId: scans.id` | 200 with the scan when it belongs to the shipment; the id of a scan of another shipment: 404 `notFound`, also though the scan id alone identifies it (R1.5, R1.7) |
| S76 decision in the body | `decideShipment` on a draft with `{"decision": "reject", "rejectionReason": "Wrong address"}`, then on another draft with `{"decision": "cancel"}` and with `{}` | 200 with state `rejected` and the reason stored, and no `ShipmentApproved` is published. `cancel`: 400 `validation` with code `enum` at `/decision`; `{}`: code `required` there; both change nothing. A decision on a rejected shipment: 409 `invalidTransition` (L5.2, L5.6, L5.10) |
| S77 approval records | `approveShipment` by alice, then `decideShipment` with `{"decision": "approve"}` by bob on another draft | Each shipment has `approvedAt`, the time of its write, and `approvedBy` the approving user from `sub`, written with the state in one write, and each approval publishes one `ShipmentApproved`; a second approval fails with 409 and leaves both unchanged (L5.7, L5.10, S4.1) |
| S78 delete only a draft | `deleteShipment` on an approved shipment, then on a draft, each with its current ETag | Approved: 409 `invalidTransition`, and the shipment stays. Draft: 204. With a stale ETag: 412 `versionMismatch`, the version is checked first (L5.9, L3.3, R4.5) |
| S79 two actions, one operation | `ShipmentDetail` on a draft and on an approved shipment | The reject action sends `{"decision": "reject"}` to `decideShipment` without a field to change it; it is enabled for the draft and disabled once approved, as the rule `reject` starts from draft (U3.9, L5.5, U3.6) |
| S80 line count | `getShipment` on a shipment with three lines, then `patchShipmentContents` that removes one; `storage.Shipment.computed.lineCount: {count: lines}` | `lineCount` is 3, then 2, counted in the read; a `lineCount` in a command body is not a property of the command, and nothing stores it (P2.13, P2.9) |
| S81 unique tags | `createShipment` with `"tags": [t1, t1]`; `CreateShipment.tags` with `uniqueItems: true` | 400 `validation` with code `uniqueItems` at `/tags`, and nothing is stored; `[t1, t2]` is accepted (D3.8, E2.3) |
| S82 open a row | `ShipmentList` with `list.open: ShipmentDetail`; the user selects the row of a shipment | `ShipmentDetail` opens at `/shipments/{id}` with the `id` of that row, and loads `getShipment` (U5.11, U5.3) |
| S83 warehouse link | `ShipmentDetail` with `fields.warehouse.link: WarehouseDetail`, on a shipment with a warehouse and on one without | The warehouse is a link to `/warehouses/{id}` with its identity, and `WarehouseDetail` loads `getWarehouse`; without a warehouse no link is shown. An unknown warehouse: 404 `notFound` on the detail view (U5.11, U5.4) |
| S84 lines tab | `ShipmentDetail` with `tabs: [ShipmentLines]`; the user opens the tab | `getShipmentLines` on `GET /shipments/{shipmentId}/lines` returns a bare array of at most 100 lines, as a shipment holds at most 100 (`maxItems` on `Shipment.lines`; a create or edit with 101 lines fails as `validation` with code `maxItems`), loaded only when the tab is first shown; the list has no filter and no pages. Removing a line in the tab reloads the tab and the detail view, so `lineCount` follows. For an unknown shipment: 404 `notFound` (U5.10, U6.7, R2.7, R1.7, D3.5) |
| S85 remove a line | `ShipmentLines` with the row action `remove` on `removeShipmentLine`, `confirm: true` | After the confirmation `DELETE /shipments/{shipmentId}/lines/{lineId}` with `shipmentId` from the route, which fills the same `Shipment.id` in `getShipmentLines`, and `lineId` from the row, as `lines.id` ends in a line: 204, and the list reloads without the line, the other lines in the order they had (`order: position`, P4.14). The id of a line of another shipment: 404 `notFound`, and nothing changes (U3.10, U3.8, R1.5) |
| S86 choose a warehouse | `ShipmentDetail` with `fields.warehouse.options: {operation: suggestWarehouses, label: name}`; the user types `Ams` and chooses a warehouse | `suggestWarehouses` on `GET /warehouses/suggestions?q=Ams` returns at most ten warehouses whose name starts with `Ams`, shown by name; the edit sends `{"warehouse": "<its id>"}` in `patchShipmentContents`, never the name. An id of no warehouse: 409 `conflict` with code `reference`, and nothing changes (U2.11, U2.2, E2.4) |
| S87 menu | `navigation` with `home: ShipmentList` and one primary entry with `badge: countShipments` | The app opens on the shipment list; the entry shows the count of all shipments, without a filter, and the count is not presented as exact (U5.9, U6.4, Q5.2) |
| S88 order of lines | `createShipment` with lines `[A, B, C]`, then `patchShipmentContents` with `[C, A]` and a new line `D` as `[C, D, A]`, then `removeShipmentLine` on `D`; `storage.Shipment.children.lines.order: position`, `packages.order: position`, `links.tags.orderBy: [name asc]`, `links.scans.orderBy: [scannedAt asc]` | `getShipment` and `getShipmentLines` return the lines as `[A, B, C]`, then `[C, D, A]`, then `[C, A]`, and `ShipmentLines` shows them in that order; packages come back in the order sent, also after a replace. Tags sent as `[urgent, fragile]` read as `[fragile, urgent]`, and scans oldest first (P4.13, P4.14, P4.15, P4.16, M4.3, U6.7) |

The separate valid error type identification fixture exercises `identify: type`, a `codeTypes` URI template and a code-specific URI (E2.2). This example keeps `identify: member`.

`schema.sql` is the complete ordered SQL input, including the added tables and columns. Storage-generated creation time uses a database default. The contract describes strategies; authored policies still decide cancellation, labels, recipient validation and restoration permissions.

## 7. Who writes what

| Generated | Authored | Runtime libraries |
|---|---|---|
| wire models and codecs | domain types and invariants | HTTP transport |
| data mappers | approval and permission policy | storage access and transactions |
| HTTP and service adapters | transaction boundary of each use case | UI widgets, controllers, navigation |
| event publishers, outbox and consumers | event handlers | message broker client |
| row and write adapters | schema and migrations | |
| form, route and action wiring | OpenAPI contract, token and representation policy | |
| | custom UI components | |

Generated code connects the three columns without taking ownership away from the application.
