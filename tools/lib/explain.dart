import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import 'spec_repository.dart';

/// Where the index of the explanations is, relative to the repository.
const explainIndexPath = 'explain/explain-index.json';

/// Who a requirement is for. Only the requirements of [author] are in the handbook.
enum Audience {
  /// Someone who writes a contract.
  author('author'),

  /// An edge case, for someone who looks it up.
  reference('reference'),

  /// Someone who builds a tool or a generator.
  toolBuilder('tool-builder'),

  /// The specification itself.
  specification('specification');

  const Audience(this.key);

  /// The value in an explanation.
  final String key;
}

/// The short explanation of one requirement.
class Explanation {
  Explanation({
    required this.requirement,
    required this.title,
    required this.audience,
    required this.inShort,
    required this.fix,
  });

  final String requirement;
  final String title;
  final Audience audience;
  final String inShort;

  /// How a contract author solves an error about the requirement, or null when no error is about it.
  final String? fix;
}

/// The short explanations of the requirements and the diagnostic codes, read from `explain/`, and the pairs of a broken
/// and a fixed contract below `examples/requirements/`.
///
/// Not every requirement has an explanation yet. What is there is checked, and [errors] says what is wrong with it.
class Explanations {
  Explanations._(this._repository) {
    _requirementsByCode = requirementsByCode(_repository);
    _readRequirements();
    _readCodes();
    _readPairs();
    _checkFixes();
  }

  /// Reads and checks the explanations of [repository]:
  ///
  /// - A file of `explain/` is named after the document of its requirements, which exist.
  /// - An explanation has a `title`, an `audience` and `inShort`, and no key words of BCP 14.
  /// - Each code of an explained requirement has a text in `explain/codes.yaml`.
  /// - A pair belongs to an explained requirement. Its broken contract expects one code, which the table of codes gives
  ///   to that requirement.
  /// - A requirement with a pair has a `fix`, and only a requirement with a code has one.
  factory Explanations.read(SpecRepository repository) => Explanations._(repository);

  static const _codesPath = 'explain/codes.yaml';
  static const _pairsPath = 'examples/requirements';

  /// The directory below [_pairsPath] with the files that the contracts of the pairs read.
  static const _support = 'support';
  static const _requiredKeys = {'title', 'audience', 'inShort'};
  static const _keys = {..._requiredKeys, 'fix'};
  static final _keyWord = RegExp(r'\b(MUST|SHALL|SHOULD|MAY)\b');
  static final _requirementLine = RegExp(r'^- \*\*(' + requirementId + r')\*\* ', multiLine: true);

  /// One line per error: `<file>: <what is wrong>`.
  final List<String> errors = [];

  /// The explanations by requirement, in the order of the documents.
  final Map<String, Explanation> requirements = {};

  /// The text of each diagnostic code that has one.
  final Map<String, String> codes = {};

  /// The requirements that have a pair.
  final Set<String> pairs = {};

  final SpecRepository _repository;
  late final Map<String, List<String>> _requirementsByCode;

  /// The diagnostic codes that report [requirement].
  List<String> codesOf(String requirement) => [
    for (final MapEntry(key: code, value: requirements) in _requirementsByCode.entries)
      if (requirements.contains(requirement)) code,
  ];

  /// The requirements that [code] reports, in the order of the table of codes.
  List<String> requirementsOf(String code) => _requirementsByCode[code] ?? const [];

  void _readRequirements() {
    final directory = Directory('${_repository.root.path}/explain');
    if (!directory.existsSync()) {
      return;
    }

    final documents = _repository.existingRequirementDocuments;
    final known = {
      for (final MapEntry(key: prefix, value: document) in documents.entries) 'explain/${_baseName(document)}': prefix,
    };
    final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('.yaml'));
    for (final file in files) {
      final path = _repository.relative(file);
      if (path != _codesPath && !known.containsKey(path)) {
        errors.add('$path: no document of requirements has this name');
      }
    }

    known.forEach((path, prefix) {
      final entries = _readMap(path);
      if (entries == null) {
        return;
      }

      final ids = _requirementLine
          .allMatches(documents[prefix]!.readAsStringSync())
          .map((match) => match.group(1)!)
          .toList();
      for (final id in entries.keys) {
        if (!ids.contains(id)) {
          errors.add('$path: $id is no requirement of ${_repository.relative(documents[prefix]!)}');
        }
      }

      for (final id in ids.where(entries.containsKey)) {
        final explanation = _explanation(path, id, entries[id]);
        if (explanation != null) {
          requirements[id] = explanation;
        }
      }
    });
  }

  Explanation? _explanation(String path, String id, Object? value) {
    if (value is! YamlMap) {
      errors.add('$path: $id is no mapping');
      return null;
    }

    final found = errors.length;
    for (final key in value.keys) {
      if (!_keys.contains(key)) {
        errors.add("$path: $id has the unknown key '$key'");
      }
    }
    for (final key in _keys) {
      if (value.containsKey(key) || _requiredKeys.contains(key)) {
        _checkText('$path: $id', key, value[key]);
      }
    }

    final audience = Audience.values.where((audience) => audience.key == value['audience']).firstOrNull;
    if (audience == null && value['audience'] is String) {
      final known = Audience.values.map((audience) => audience.key).join(', ');
      errors.add("$path: $id has the unknown audience '${value['audience']}'; choose one of: $known");
    }
    if (errors.length > found) {
      return null;
    }

    return Explanation(
      requirement: id,
      title: value['title'] as String,
      audience: audience!,
      inShort: value['inShort'] as String,
      fix: value['fix'] as String?,
    );
  }

  void _readCodes() {
    final texts = _readMap(_codesPath) ?? const {};
    texts.forEach((code, text) {
      if (!_requirementsByCode.containsKey(code)) {
        errors.add('$_codesPath: $code is not in the table of spec/contract.md');
      } else if (_checkText(_codesPath, '$code', text)) {
        codes['$code'] = text as String;
      }
    });

    final needed = requirements.keys.expand(codesOf).toSet();
    for (final code in needed) {
      if (!texts.containsKey(code)) {
        errors.add('$_codesPath: $code has no text, and explain/ explains a requirement of it');
      }
    }
  }

  void _readPairs() {
    final directory = Directory('${_repository.root.path}/$_pairsPath');
    if (!directory.existsSync()) {
      return;
    }

    final names = directory.listSync().whereType<Directory>().map(_directoryName).toList()..sort();
    for (final name in names.where((name) => name != _support)) {
      final path = '$_pairsPath/$name';
      final broken = _repository.file('$path/broken.yaml');
      final fixed = _repository.file('$path/fixed.yaml');
      if (!requirements.containsKey(name)) {
        errors.add('$path: explain/ has no explanation of $name');
      } else if (!broken.existsSync() || !fixed.existsSync()) {
        errors.add('$path: a pair is a broken.yaml and a fixed.yaml');
      } else {
        pairs.add(name);
        _checkPair(path, name, broken, fixed);
      }
    }
  }

  void _checkPair(String path, String requirement, File broken, File fixed) {
    final expected = expectedCodes(broken.readAsStringSync());
    if (expected.length != 1) {
      errors.add("$path/broken.yaml: starts with one line '# expect: RIALTO-...'");
    } else if (!requirementsOf(expected.single).contains(requirement)) {
      errors.add(
        '$path/broken.yaml: ${expected.single} does not report $requirement, by the table of spec/contract.md',
      );
    }

    if (expectedCodes(fixed.readAsStringSync()).isNotEmpty) {
      errors.add('$path/fixed.yaml: is valid, so it expects no code');
    }
  }

  void _checkFixes() {
    for (final MapEntry(key: id, value: explanation) in requirements.entries) {
      if (explanation.fix == null && pairs.contains(id)) {
        errors.add('explain: $id has a pair and no fix');
      }
      if (explanation.fix != null && codesOf(id).isEmpty) {
        errors.add('explain: $id has a fix, and no code reports it');
      }
    }
  }

  /// The YAML mapping at [path], or null when there is no such file or it is something else.
  YamlMap? _readMap(String path) {
    final file = _repository.file(path);
    if (!file.existsSync()) {
      return null;
    }

    try {
      final content = loadYaml(file.readAsStringSync());
      if (content is YamlMap) {
        return content;
      }
      errors.add('$path: is no mapping');
    } on YamlException catch (exception) {
      errors.add('$path: line ${(exception.span?.start.line ?? 0) + 1}: ${exception.message}');
    }
    return null;
  }

  /// Returns whether [value], the text of [key], is a text without key words, and reports it when it is not.
  bool _checkText(String place, String key, Object? value) {
    if (value is! String || value.trim().isEmpty) {
      errors.add('$place: $key is no text');
      return false;
    }

    final keyWord = _keyWord.firstMatch(value)?.group(1);
    if (keyWord != null) {
      errors.add("$place: $key has the key word '$keyWord', which belongs to requirements");
      return false;
    }
    return true;
  }

  /// The name of the file of the explanations of [document]: `mapping.yaml` of `spec/profiles/mapping.md`.
  static String _baseName(File document) => document.uri.pathSegments.last.replaceFirst(RegExp(r'\.md$'), '.yaml');

  static String _directoryName(Directory directory) =>
      directory.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);
}

/// Writes the index of the explanations of the specification below [root], and returns what is wrong with them. With
/// errors it writes nothing.
///
/// Tools read the index, so they need none of the other files: it has the texts of `explain/`, and for each requirement
/// its codes, its capabilities, its pair, and where the specification and the handbook have it. A second run changes
/// nothing.
List<String> writeExplainIndex(Directory root) {
  final repository = SpecRepository(root);
  final explanations = Explanations.read(repository);
  if (explanations.errors.isNotEmpty) {
    return explanations.errors;
  }

  final index = _ExplainIndex(repository, explanations).toJson();
  repository.file(explainIndexPath).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(index)}\n');
  return const [];
}

class _ExplainIndex {
  _ExplainIndex(this._repository, this._explanations);

  /// The version of the form of the index. It goes up when a tool that reads the older form can no longer do so.
  static const _formatVersion = 1;
  static final _schemaName = RegExp(r'^contract-(.+)\.schema\.json$');
  static final _groupHeading = RegExp(r'^#{2,3} (([ACKDELMPQRSUV]\d+)\. .*)$');
  static final _capabilityRow = RegExp(r'^\| `([a-z][a-z0-9.-]*)` \|.*\| ([^|]+) \|$');
  static final _sectionHeading = RegExp(r'^## (.*)$');
  static final _rulesLine = RegExp(r'^Rules?: ');
  static final _requirement = RegExp(requirementId);

  final SpecRepository _repository;
  final Explanations _explanations;

  Map<String, Object?> toJson() {
    final sections = _handbookSections();
    return {
      'formatVersion': _formatVersion,
      'specification': _specificationVersion(),
      'requirements': {
        for (final explanation in _explanations.requirements.values)
          explanation.requirement: _requirementJson(explanation, sections),
      },
      'codes': {
        for (final MapEntry(key: code, value: text) in _explanations.codes.entries)
          code: {'inShort': text, 'requirements': _explanations.requirementsOf(code)},
      },
    };
  }

  Map<String, Object?> _requirementJson(Explanation explanation, Map<String, List<Map<String, String>>> sections) {
    final id = explanation.requirement;
    final document = _repository.existingRequirementDocuments[id[0]]!;
    final pair = 'examples/requirements/$id';
    return {
      'title': explanation.title,
      'audience': explanation.audience.key,
      'inShort': explanation.inShort,
      if (explanation.fix != null) 'fix': explanation.fix,
      'codes': _explanations.codesOf(id),
      'capabilities': _capabilities(document, id),
      'specification': '${_repository.relative(document)}#${_groupAnchor(document, id)}',
      'handbook': sections[id] ?? const <Map<String, String>>[],
      if (_explanations.pairs.contains(id)) 'pair': {'broken': '$pair/broken.yaml', 'fixed': '$pair/fixed.yaml'},
    };
  }

  /// The version of the contract format, from the name of its JSON Schema.
  String _specificationVersion() => Directory(
    '${_repository.root.path}/spec',
  ).listSync().map((entry) => _schemaName.firstMatch(entry.uri.pathSegments.last)?.group(1)).nonNulls.single;

  /// The anchor of the heading of the group of [id], such as `m3-presence-and-conversions`.
  String _groupAnchor(File document, String id) {
    final group = id.substring(0, id.indexOf('.'));
    final heading = document
        .readAsLinesSync()
        .map(_groupHeading.firstMatch)
        .nonNulls
        .firstWhere((match) => match.group(2) == group);
    return headingAnchor(heading.group(1)!);
  }

  /// The capabilities whose row under the heading Capabilities in [document] names [id], or the requirement that [id] is a part of.
  List<String> _capabilities(File document, String id) {
    final whole = id.replaceFirst(RegExp(r'[a-z]$'), '');
    final section = document
        .readAsLinesSync()
        .skipWhile((line) => line != '## Capabilities')
        .skip(1)
        .takeWhile((line) => !_sectionHeading.hasMatch(line));
    return [
      for (final row in section.map(_capabilityRow.firstMatch).nonNulls)
        if (_requirement.allMatches(row.group(2)!).any((match) => {id, whole}.contains(match.group(0)))) row.group(1)!,
    ];
  }

  /// Per requirement, the sections of the handbook that name it in their line `Rule:` or `Rules:`.
  Map<String, List<Map<String, String>>> _handbookSections() {
    final sections = <String, List<Map<String, String>>>{};
    final chapters = _repository.markdownFiles.where((file) => _repository.relative(file).startsWith('handbook/'));
    for (final chapter in chapters) {
      var title = '';
      for (final line in chapter.readAsLinesSync()) {
        title = _sectionHeading.firstMatch(line)?.group(1) ?? title;
        if (!_rulesLine.hasMatch(line)) {
          continue;
        }

        final link = '${_repository.relative(chapter)}#${headingAnchor(title)}';
        for (final id in _requirement.allMatches(line).map((match) => match.group(0)!).toSet()) {
          sections.putIfAbsent(id, () => []).add({'title': title, 'link': link});
        }
      }
    }
    return sections;
  }
}
