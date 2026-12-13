# Tooling

This page lists the tooling that implements the Rialto specification. It is informative: what a tool must do is
defined in the [specification](../spec/overview.md).

Everything needed to read and validate a contract is in this repository: the [contract format](../spec/contract.md)
with its [JSON Schema](../spec/contract-1.0.0.schema.json) and the [shared test contracts](../examples/contracts/README.md).
Anyone may build tooling or generators for it. For a tool that exports a contract from annotated source code, the
[annotations](annotations.md) page recommends names derived from the specification, so that the same term reads
the same in every language. A tool may choose its own.

The guides explain a feature in depth: why it exists, what a tool does in each situation, its edge cases and its
design decisions. They cite the requirements rather than repeat them.

- [Validation and diagnostics](guides/validation-and-diagnostics.md)
- [Contracts over several files](guides/contracts-over-several-files.md)
- [Sources and references](guides/sources-and-references.md)
- [Remote sources and the lock](guides/remote-sources.md)
- [Types](guides/types.md)

## Reference implementations

The owner develops these alongside the specification, slice by slice:

| Repository | Language | What it is | In slice 0 |
|---|---|---|---|
| [rialto-jvm](https://github.com/buijs-dev/rialto-jvm) | Kotlin | The command-line tool `rialto`, a Gradle plugin, and a library with a typed contract model | Loading, validation (`rialto validate`), bundling (`rialto bundle`) and `rialto conformance` |
| [rialto-dart](https://github.com/buijs-dev/rialto-dart) | Dart | The library a generator written in Dart reads a contract with | The model of the contract format |
| [fabrio-jvm](https://github.com/buijs-dev/fabrio-jvm) | Kotlin | Fabrio, the reference generator for the server ([fabrio.buijs.dev](https://fabrio.buijs.dev/)) | Reading a contract into its intermediate representation |
| [fabrio-dart](https://github.com/buijs-dev/fabrio-dart) | Dart | Fabrio, the reference generator for the client | Reading a contract into the intermediate representation of a client |

Of these, only `rialto` validates. It checks a contract, with the
[standard diagnostic codes](../spec/contract.md#standard-diagnostic-codes), and bundles it into one document; a
generator in any language reads the result.

## Conformance

`rialto conformance` runs a command once per [shared test contract](../examples/contracts/README.md) and reports
which it passes. The command can be any tool, in any language:

```sh
rialto conformance --spec <checkout of this repository> -- <your tool> validate {contract}
```

A valid test contract passes when the command exits with `0`. An invalid one passes when the command exits with
another status and its output names every code in the `# expect: RIALTO-…` lines of the test contract.

The rest of this page, with generators, the registry and how to write a generator, follows with the slices that
bring them.
