import 'dart:io';

import 'spec_repository.dart';

/// Writes the `Examples:` line under every requirement group of the specification below [root], and returns how
/// many groups have one.
///
/// The line links the scenarios of the Shipment example that list a requirement of the group
/// (`examples/shipment/README.md`), and the test contracts that belong to the group: an invalid test contract through
/// the requirement its diagnostic code enforces (the table in `spec/contract.md`), a valid one through the groups
/// listed in [validTestContracts]. A group without examples gets no line, and `check_spec` reports it. Run it after
/// adding a scenario or a test contract. A second run changes nothing.
int writeExampleLinks(Directory root) {
  final repository = SpecRepository(root);
  final scenarios = _scenariosByGroup(repository);
  final testContracts = _testContractsByGroup(repository);

  var groupsWithExamples = 0;
  for (final document in repository.existingRequirementDocuments.entries) {
    final prefix = document.key;
    final file = document.value;
    // From the directory of the document up to the repository: `spec/core.md` is one directory deep.
    final up = '../' * (repository.relative(file).split('/').length - 1);

    final withoutLines = file.readAsStringSync().replaceAll(_examplesLine, '');
    final groupHeading = RegExp('^(### |## )($prefix\\d+)\\. [^\\n]+', multiLine: true);
    final withLines = withoutLines.replaceAllMapped(groupHeading, (match) {
      final heading = match.group(0)!;
      final group = match.group(2)!;
      final examples = _examples(group, scenarios[group] ?? {}, testContracts[group] ?? {}, up);
      if (examples == null) {
        return heading;
      }

      groupsWithExamples++;
      return '$heading\n\nExamples: $examples.';
    });

    file.writeAsStringSync(withLines);
  }
  return groupsWithExamples;
}

/// The valid test contracts and the requirement groups they are an example of. A contract over several files is
/// named by its directory. An entry is added with its test contract.
const validTestContracts = {
  'valid/domain.yaml': ['D2', 'D3'],
  'valid/fragments/': ['K5'],
  'valid/fragments-recursive/': ['K5'],
  'valid/jsonschema-root.yaml': ['M2'],
  'valid/jsonschema-source.yaml': ['K1', 'M2'],
  'valid/mapping-paths.yaml': ['M2', 'M3'],
  'valid/minimal.yaml': ['K1'],
  'valid/property-rules.yaml': ['D3'],
  // The contract of the Starter conformance level: one small application.
  'valid/starter.yaml': ['D2', 'D4', 'M1', 'M2', 'R1', 'R4', 'E1', 'E2'],
  'valid/type-expressions.yaml': ['K2'],
};

/// Groups that need no example: their requirements apply to the specification itself, not to a contract or a
/// generator.
const exemptGroups = {'C7': 'none: these requirements apply to the specification itself'};

final _examplesLine = RegExp(r'\n\nExamples: [^\n]*');
final _scenarioRow = RegExp(r'^\| (S\d\d) ');
final _codeRow = RegExp(r'^\| `(RIALTO-\w+)` \|.*\| ([^|]+) \|$');
final _requirement = RegExp(r'[ACKDELMPQRSUV]\d+\.\d+');

/// What follows `Examples: ` for [group], or null when the group gets no line.
String? _examples(String group, Set<String> scenarios, Set<String> testContracts, String up) {
  if (exemptGroups.containsKey(group)) {
    return exemptGroups[group];
  }

  final parts = <String>[];
  if (scenarios.isNotEmpty) {
    final ids = (scenarios.toList()..sort()).join(', ');
    parts.add('scenarios $ids of the [Shipment example](${up}examples/shipment/README.md#6-scenarios)');
  }

  if (testContracts.isNotEmpty) {
    final links = (testContracts.toList()..sort()).map((path) => '[`$path`](${up}examples/contracts/$path)');
    parts.add('test contracts ${links.join(', ')}');
  }

  return parts.isEmpty ? null : parts.join('; ');
}

/// Per requirement group, the scenarios of the Shipment example that list one of its requirements: the rows of the
/// scenario table in `examples/shipment/README.md`.
Map<String, Set<String>> _scenariosByGroup(SpecRepository repository) {
  final byGroup = <String, Set<String>>{};
  final readme = repository.file('examples/shipment/README.md');
  if (!readme.existsSync()) {
    return byGroup;
  }

  for (final line in readme.readAsLinesSync()) {
    final row = _scenarioRow.firstMatch(line);
    if (row == null) {
      continue;
    }

    for (final requirement in _requirement.allMatches(line)) {
      byGroup.putIfAbsent(_group(requirement.group(0)!), () => {}).add(row.group(1)!);
    }
  }
  return byGroup;
}

/// Per requirement group, the test contracts that are an example of it, as paths relative to `examples/contracts`.
Map<String, Set<String>> _testContractsByGroup(SpecRepository repository) {
  final byGroup = <String, Set<String>>{};
  void add(String group, String testContract) => byGroup.putIfAbsent(group, () => {}).add(testContract);

  final requirementsOfCode = _requirementsByCode(repository);
  for (final testContract in repository.invalidTestContracts) {
    // A test contract without `# expect:` has no group; check_spec reports it.
    for (final code in expectedCodes(testContract.readAsStringSync())) {
      for (final requirement in requirementsOfCode[code] ?? const <String>[]) {
        add(_group(requirement), _name(repository, testContract));
      }
    }
  }

  validTestContracts.forEach((path, groups) {
    final exists =
        FileSystemEntity.typeSync('${repository.root.path}/examples/contracts/$path') != FileSystemEntityType.notFound;

    if (!exists) {
      return;
    }

    for (final group in groups) {
      add(group, path);
    }
  });

  return byGroup;
}

/// Per diagnostic code, the requirements the last column of its row in `spec/contract.md` names.
Map<String, List<String>> _requirementsByCode(SpecRepository repository) {
  final byCode = <String, List<String>>{};
  for (final line in repository.file('spec/contract.md').readAsLinesSync()) {
    final row = _codeRow.firstMatch(line);
    if (row == null) {
      continue;
    }

    byCode[row.group(1)!] = _requirement.allMatches(row.group(2)!).map((match) => match.group(0)!).toList();
  }
  return byCode;
}

/// The group of a requirement: `K5` of `K5.2`.
String _group(String requirement) => requirement.substring(0, requirement.indexOf('.'));

/// A test contract as the Examples line names it: its path below `examples/contracts`, and for a contract over
/// several files its directory, with a `/` at the end.
String _name(SpecRepository repository, File testContract) {
  final path = repository.relative(testContract).substring('examples/contracts/'.length);
  const rootFile = 'contract.rialto.yaml';
  return path.endsWith('/$rootFile') ? path.substring(0, path.length - rootFile.length) : path;
}
