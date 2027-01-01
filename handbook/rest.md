# REST operations

An operation is one thing that a client can ask of your service, such as getting an order. Your OpenAPI document already
says which URL it has, which parameters, and what the JSON looks like. The contract points at it and adds what it means
in your domain. This chapter is for everyone who writes a contract. The rules themselves are in the
[REST profile](../spec/profiles/rest.md), and when the two differ, the profile is right. Numbers such as R1.5 point to
them.

## At a glance

- **The API stays in the OpenAPI document.** `rest` points at an operation there. You do not repeat its URL, status
  codes or media types.
- **Every path and query parameter belongs to a property,** which you name under `parameters`. Equal names never
  correspond by themselves.
- **A plain list has a maximum.** `output: list<Warehouse>` needs `maxItems`.

| I want to … | Use | Rule |
|---|---|---|
| connect an operation to the API | `rest: api#/paths/~1orders/get` | [R1](../spec/profiles/rest.md#r1-sources-and-identity) |
| say which property a parameter is | `parameters: {orderId: id}` | [R1.5](../spec/profiles/rest.md#r1-sources-and-identity) |
| address something in a list | `parameters: {lineId: lines.id}` | [R1.5e](../spec/profiles/rest.md#r1-sources-and-identity) |
| name what an operation is about | `subject: Shipment` | [R1.5d](../spec/profiles/rest.md#r1-sources-and-identity), [R1.7](../spec/profiles/rest.md#r1-sources-and-identity) |
| return a plain list | `output: list<Warehouse>`, `maxItems: 10` | [R2.7](../spec/profiles/rest.md#r2-schemas-and-wire-representation) |

| When you write nothing | You get |
|---|---|
| `rest` | a local operation, without HTTP |
| `output` | a response without a value of your domain |

## How do I connect an operation to the API?

`rest` is the name of an OpenAPI source, then `#`, then the place of the operation in that document. In a place, every
`/` of a URL is written as `~1`:

```yaml
operations:
  getWarehouse:
    rest: api#/paths/~1warehouses~1{warehouseId}/get
    parameters: {warehouseId: id}
    output: Warehouse
```

This is `GET /warehouses/{warehouseId}` of the source `api`. `output` is the type that the response carries.

When two versions of your API have the operation, name both:

```yaml
    rest:
      api: api#/paths/~1shipments~1{shipmentId}/get
      apiV1: apiV1#/paths/~1shipments~1{shipmentId}/get
```

**Watch out**

- The key and the reference name the same source: `apiV1: api#/…` is an error.
- `rest` points at the method (`/get`), not at the path.

## What do I do with the parameters?

The URL says `shipmentId`, your domain says `id`. You write down that they are the same:

```yaml
  getShipment:
    rest: api#/paths/~1shipments~1{shipmentId}/get
    parameters: {shipmentId: id}
    output: Shipment
```

Leave it out, and the contract is rejected:

```text
error[RIALTO-P015] shipment.rialto.yaml:708:3 #/operations/getShipment/parameters:
  Parameter 'shipmentId' of api#/paths/~1shipments~1{shipmentId}/get is not mapped (R1.5b)
```

**Which type has the property?** One that the operation names: its `input`, its `output`, or its `subject`. Use
`subject` when the parameter is about something else than what goes in or comes out. A scan belongs to a shipment, and
the URL names both:

```yaml
  getShipmentScan:
    rest: api#/paths/~1shipments~1{shipmentId}~1scans~1{scanId}/get
    subject: Shipment
    parameters: {shipmentId: id, scanId: scans.id}
    output: TrackingScan
```

`scans.id` goes through a list. It picks the one scan with that `id`, so such a path always ends at the identity of the
element.

**Why.** A tool that guesses by name finds nothing for `shipmentId`, or finds the wrong `id`. Then you get another
shipment than you asked for.

**Watch out**

- With a `subject`, a parameter in the path always maps to the subject. A query parameter can also map to the input or the
  output. When more than one of them has the property, the `input` counts first, then the `subject`, then the `output`.
- A `shape` counts with every property of its source, also the ones it does not select. `PatchShipmentNote` carries only
  `note`, and still `{shipmentId: id}` works.
- When an element has an identity of several properties, such as `[carrier, zone]`, map a parameter to each of them.
- The two sides hold the same kind of value: a `uuid` in the API does not map to an `int32`. The table is in
  [which types fit together](mapping.md#which-types-fit-together).
- A parameter is also a condition. `/shipments/{shipmentId}/scans/{scanId}` with the scan of another shipment gives
  not found.
- Headers and cookies do not belong here. Keys such as `precondition` and `idempotency` name the headers they use.
- The parameters for filtering and paging are under `list.wire`, and you do not repeat them. `{limit: size}` looks like a
  filter on the size, but `limit` is the length of the page, so it is an error.
- A parameter can be an object, such as `?area[city]=Utrecht&area[radius]=10`. Name its schema under
  `components/schemas`, and add a mapping from that schema toward your type:

  ```yaml
  mappings:
    - source: api#/components/schemas/AreaFilter
      target: Area
      direction: toTarget
      properties: {city: {source: city}, radiusKm: {source: radius}}
  ```

  Without it, nothing says that `radius` is your `radiusKm`. Does a client fill the parameter from `Area` too? Then use
  `direction: both`.

Rules: [R1.5](../spec/profiles/rest.md#r1-sources-and-identity), [R1.5b](../spec/profiles/rest.md#r1-sources-and-identity), [R1.5c](../spec/profiles/rest.md#r1-sources-and-identity), [R1.5d](../spec/profiles/rest.md#r1-sources-and-identity), [R1.5e](../spec/profiles/rest.md#r1-sources-and-identity), [R1.5f](../spec/profiles/rest.md#r1-sources-and-identity), [R1.5h](../spec/profiles/rest.md#r1-sources-and-identity)

## How do I return a plain list?

For a few results that fit in one response, such as suggestions while someone types:

```yaml
  suggestWarehouses:
    rest: api#/paths/~1warehouses~1suggestions/get
    parameters: {q: name}
    output: list<Warehouse>
    maxItems: 10
```

The response is a JSON array with at most ten warehouses.

**Why.** Without pages, nothing else keeps the response from growing with your table.

**Watch out**

- The response in the OpenAPI document is an array too. An object with the array inside does not count.
- When nothing is found, the response is `[]`. A `204` without a body next to the `200` is an error.
- When a mapping connects `Warehouse` to a schema of this API, the items of the array are that schema.
- A list with pages is something else: it has `list`, and its output is `Warehouse`, without `list<…>`.
- `maxItems` under an operation only belongs to a plain list. It can be lower than the `maxItems` in the OpenAPI document,
  and not higher.

Rules: [R2.7](../spec/profiles/rest.md#r2-schemas-and-wire-representation), [R2.7a](../spec/profiles/rest.md#r2-schemas-and-wire-representation), [R2.7b](../spec/profiles/rest.md#r2-schemas-and-wire-representation), [R2.7c](../spec/profiles/rest.md#r2-schemas-and-wire-representation), [R2.7d](../spec/profiles/rest.md#r2-schemas-and-wire-representation)

## I got an error. What now?

| Code | What is wrong | Read |
|---|---|---|
| `RIALTO-P015` | A parameter has no property, or not one that fits. Or a parameter of `list.wire` is in `parameters` too | [parameters](#what-do-i-do-with-the-parameters) |
| `RIALTO-P033` | A plain list has no maximum or one above that of the API, has pages too, or is not what the API returns. Or an operation without a plain list has `maxItems` | [plain lists](#how-do-i-return-a-plain-list) |
| `RIALTO-S002` | `rest` points at nothing in the OpenAPI document | [connect an operation](#how-do-i-connect-an-operation-to-the-api) |

All codes are in the [standard diagnostic codes](../spec/contract.md#standard-diagnostic-codes).

## Not in this chapter

- **Security, `If-Match`, conditional reads and files:** [R3](../spec/profiles/rest.md#r3-security),
  [R4](../spec/profiles/rest.md#r4-clients-and-server-adapters), [R6](../spec/profiles/rest.md#r6-conditional-reads) and
  [R7](../spec/profiles/rest.md#r7-binary-content).
- **Lists with pages, filters and sorting**, and **creating, changing and deleting**: they need the query and lifecycle
  profiles, which are not published yet.
- **What a generated client and server do:** [R4](../spec/profiles/rest.md#r4-clients-and-server-adapters).
