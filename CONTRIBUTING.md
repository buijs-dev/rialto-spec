# Contributing

## Before you open a pull request

1. Run the checks; they must report OK. They are Dart scripts and need only the [Dart SDK](https://dart.dev/get-dart):

   ```sh
   (cd tools && dart pub get)               # once
   dart run tools/bin/check_spec.dart
   dart run tools/bin/example_links.dart    # must leave the Markdown unchanged
   dart run tools/bin/explain_index.dart    # must leave explain/explain-index.json unchanged
   ```

   The checks cover the documents: identifiers, key words, references, terms, links, the `Examples:` lines and the explanations. Whether
   an example is a valid contract is checked by the tooling: [rialto-jvm](https://github.com/buijs-dev/rialto-jvm)
   tests itself against the test contracts and the snippets of this repository.

   After a change to `tools/`, also run its tests:

   ```sh
   cd tools && dart test && dart analyze && dart format --output=none --set-exit-if-changed .
   ```

2. Add a line under `[Unreleased]` in the [changelog](CHANGELOG.md).

3. Does the pull request start or finish a slice in this repository? Set its status in [roadmap.yaml](roadmap.yaml) to
   `in-progress` or `done`. This is a fixed step of every slice, in every repository with a `roadmap.yaml`.

## Layout

| Path | Contents |
|---|---|
| `spec/overview.md`, `spec/contract.md`, `spec/core.md` | What applies everywhere |
| `spec/contract-1.0.0.schema.json` | JSON Schema of the contract format |
| `spec/profiles/` | One profile per layer (from slice 1, one slice per profile) |
| `spec/generators.md` | What a generator must document; generators themselves live in their own repositories (slice 10) |
| `handbook/` | One chapter per profile for contract authors (informative); see [Handbook](#handbook) |
| `explain/` | A short explanation per requirement and per diagnostic code (informative), and the index that tools read; see [Explanations](#explanations) |
| `docs/` | Tooling overview and the vocabulary of the annotations (informative) |
| `docs/guides/` | One guide per feature (informative): Why, How it works, Scenarios, Edge cases, Design decisions, Requirements. A guide cites requirements and does not repeat them |
| `GOVERNANCE.md` | Roles, decisions, versions and conformance |
| `site/` | The site at [rialto.buijs.dev](https://rialto.buijs.dev/), built from the Markdown of this repository; see [site/README.md](site/README.md) to run it locally and for where its pages come from |
| `roadmap-slices.yaml`, `roadmap.yaml` | The slices on the way to 1.0.0, and what this repository does in each; the site shows them as the [roadmap](https://rialto.buijs.dev/roadmap/) |
| `examples/shipment/` | The one example every document draws from (grows with the slices) |
| `examples/contracts/` | Shared test contracts every implementation must validate the same way |
| `examples/requirements/` | Per requirement, a contract that breaks it and the same contract repaired; see [Explanations](#explanations) |
| `tools/bin/check_spec.dart` | Consistency checks of the documents |
| `tools/bin/example_links.dart` | Writes the `Examples:` lines under the requirement groups |
| `tools/bin/explain_index.dart` | Writes `explain/explain-index.json` |
| `tools/lib/`, `tools/test/` | The code of the scripts, and its tests |

A profile has the sections Purpose, Example, Terms, Contract, Capabilities, Requirements and Rationale, in that order. Extra sections may be added after Terms and before Capabilities.

## Requirements

Write a requirement as a list item starting with its identifier:

```markdown
- **M2.4** A generator MUST …
```

| Prefix | Document | Prefix | Document |
|---|---|---|---|
| C | core | P | persistence |
| K | contract | Q | query |
| A | events | R | REST |
| D | domain | S | auth |
| E | errors | U | presentation |
| L | lifecycle | V | versioning |
| M | mapping | | |

- Identifiers are stable. Never reuse a removed one.
- A requirement with many rules is split into parts with a letter, such as **M3.5b**. M3.5 stays, with what holds for all parts. The parts follow it, from `a` on. A letter is never used again.
- Key words (MUST, SHOULD, MAY, and their NOT forms) are capitals, and only inside requirements.
- An obligation on generators reads "A generator MUST document …".
- Capabilities are named `<profile>.<name>` and refer only to requirements of their own profile.
- A deliberate choice, or a rejected alternative, goes into the Rationale section of its document: one to three lines saying why.

## Writing style

- No history, no references to earlier projects or specific runtime libraries.
- Write "and" or "or" instead of a slash; use a list or table for more than three items.
- Add a MUST NOT only for a pitfall the positive rule does not already exclude.
- One rule per sentence. Start a new sentence instead of joining two with a semicolon, and add a contrast ("X, not Y") only when a reader would otherwise assume Y.
- Use "binding" only as field binding, operation binding or protocol binding (as CloudEvents defines it).
- Implementation status and known gaps belong in the implementation's repository.
- Every requirement group shows its use: a line `Examples:` under its heading links to the Shipment scenarios and test contracts that exercise it. Run `dart run tools/bin/example_links.dart` after adding a scenario or test contract.

## Handbook

The specification decides, the handbook explains. When the two differ, the specification is right.

- Write for someone who writes a contract and does not know the specification.
- Start a chapter with "At a glance": the most important rules, what you get when you write nothing, and a table from
  what the reader wants to what they write.
- Every other heading is a question or a task. Below it come an example, the reason, a list "Watch out" and links to the
  requirements. Leave out a part that has nothing to say.
- "Watch out" names what a reader would expect and what does not happen. It names no library.
- Do not use the key words of BCP 14 in capitals. They belong to requirements.
- Take examples from Shipment and the test contracts where they fit, and validate every example with the tooling. When
  an example shows a choice of Shipment, say so.
- End with what the chapter leaves out, and where to find it.

## Explanations

`explain/` has the short text that a tool shows with an error. The specification decides here too.

- `explain/<document>.yaml` is named after the document of the requirements, such as `mapping.yaml`. Per requirement:

  | Key | Required | Contents |
  |---|---|---|
  | `title` | yes | What the requirement is about, in a few words |
  | `audience` | yes | `author`: it is in the handbook. `reference`: an edge case. `tool-builder`: only for who builds a tool or generator. `specification`: about the specification itself, such as C7 |
  | `inShort` | yes | The rule in one or two sentences, without the key words of BCP 14 |
  | `fix` | with a pair | How a contract author solves the error. Only for a requirement that a diagnostic code reports |

- `explain/codes.yaml` has one line per diagnostic code.
- `examples/requirements/<requirement>/` is a pair: `broken.yaml` gives exactly one error, about that requirement, and
  `fixed.yaml` is valid. Keep the difference as small as possible. Add a pair when a contract author can get an error
  about the requirement. The other test contracts belong to a code, because a code does not say which requirement it is.
- After a change, run `dart run tools/bin/explain_index.dart`. A requirement is linked to a section of the handbook by
  the line `Rule:` or `Rules:` of that section.

## What the checks cover

- Requirement identifiers: unique, correct prefix, and every reference resolves.
- Key words inside requirements: no lowercase or mixed case.
- Capability tables: naming and references.
- Terminology: "binding" and forbidden names.
- Links and anchors.
- Explanations: complete, about requirements and codes that exist, and with pairs that expect a code of their requirement. Whether a pair is broken and valid as it says is tested by the tooling.
- The checks cover the documents and examples that exist; a reference to a requirement of a profile that has not arrived yet is accepted.
- With `pyyaml` and `jsonschema` installed: the Shipment contract (once it is there), `examples/contracts/valid/` and every YAML block in the Markdown whose keys are contract sections, against the JSON Schema. Start a YAML block that is not a contract, such as a lock file, with a comment that names the file, such as `# shipment.rialto.lock`. The `invalid/` contracts need real tooling and are not checked here, except the contracts over several files.
