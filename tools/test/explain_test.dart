import 'dart:convert';
import 'dart:io';

import 'package:rialto_spec_tools/explain.dart';
import 'package:rialto_spec_tools/spec_repository.dart';
import 'package:test/test.dart';

import 'repository_copy.dart';

void main() {
  const mapping = 'explain/mapping.yaml';
  const codes = 'explain/codes.yaml';
  const pair = 'examples/requirements/M3.5b';

  late Directory repository;

  setUp(() => repository = copyOfTheRepository());

  List<String> errors() => Explanations.read(SpecRepository(repository)).errors;

  File file(String path) => File('${repository.path}/$path');

  group('the explanations', () {
    test('of the repository are right', () {
      expect(errors(), isEmpty);
    });

    test('may be absent', () {
      Directory('${repository.path}/explain').deleteSync(recursive: true);
      Directory('${repository.path}/examples/requirements').deleteSync(recursive: true);

      expect(errors(), isEmpty);
    });

    test('of a document that does not exist', () {
      write(repository, 'explain/mappings.yaml', '{}\n');

      expect(errors(), ['explain/mappings.yaml: no document of requirements has this name']);
    });

    test('of a requirement that does not exist', () {
      edit(repository, mapping, 'M3.5a:', 'M3.99:');

      expect(errors(), ['$mapping: M3.99 is no requirement of spec/profiles/mapping.md']);
    });

    test('with a key that is unknown, and one that is missing', () {
      edit(repository, mapping, '  title: Where the rules', '  titel: Where the rules');

      expect(errors(), ["$mapping: M3.5a has the unknown key 'titel'", '$mapping: M3.5a: title is no text']);
    });

    test('with an unknown audience', () {
      edit(repository, mapping, 'audience: reference', 'audience: everyone');

      expect(errors(), [
        "$mapping: M3.5a has the unknown audience 'everyone'; choose one of: author, reference, tool-builder, "
            'specification',
      ]);
    });

    test('with a key word of a requirement', () {
      edit(repository, mapping, 'You state in', 'You MUST state in');

      expect(errors(), ["$mapping: M3.5: inShort has the key word 'MUST', which belongs to requirements"]);
    });

    test('that are no mapping', () {
      edit(repository, mapping, 'M3.5:\n', 'M3.1: text\nM3.5:\n');

      expect(errors(), ['$mapping: M3.1 is no mapping']);
    });

    test('in a file that is no YAML, or no mapping', () {
      write(repository, codes, 'a: b: c\n');
      write(repository, 'explain/core.yaml', '- C1.1\n');

      expect(errors(), containsAll([startsWith('$codes: line 1: '), 'explain/core.yaml: is no mapping']));
    });

    test('with a fix while no code reports the requirement', () {
      edit(repository, mapping, '  audience: reference\n', '  audience: reference\n  fix: Nothing.\n');

      expect(errors(), ['explain: M3.5a has a fix, and no code reports it']);
    });
  });

  group('the codes', () {
    test('a code without a text', () {
      edit(repository, codes, 'RIALTO-P050:', 'RIALTO-P051:');

      expect(errors(), ['$codes: RIALTO-P050 has no text, and explain/ explains a requirement of it']);
    });

    test('a code that is not in the table', () {
      edit(repository, codes, 'RIALTO-P050:', 'RIALTO-P999: No code.\nRIALTO-P050:');

      expect(errors(), ['$codes: RIALTO-P999 is not in the table of spec/contract.md']);
    });
  });

  group('the pairs', () {
    test('a pair of a requirement without an explanation', () {
      Directory('${repository.path}/$pair').renameSync('${repository.path}/examples/requirements/M3.1');

      expect(errors(), ['examples/requirements/M3.1: explain/ has no explanation of M3.1']);
    });

    test('a pair with one contract', () {
      file('$pair/fixed.yaml').deleteSync();

      expect(errors(), ['$pair: a pair is a broken.yaml and a fixed.yaml']);
    });

    test('a broken contract without a code', () {
      edit(repository, '$pair/broken.yaml', '# expect: RIALTO-P050\n', '');

      expect(errors(), ["$pair/broken.yaml: starts with one line '# expect: RIALTO-...'"]);
    });

    test('a broken contract with the code of another requirement', () {
      edit(repository, '$pair/broken.yaml', 'RIALTO-P050', 'RIALTO-P052');

      expect(errors(), [
        '$pair/broken.yaml: RIALTO-P052 does not report M3.5b, by the table of spec/contract.md',
      ]);
    });

    test('a fixed contract that expects a code', () {
      edit(repository, '$pair/fixed.yaml', '# LEGACY', '# expect: RIALTO-P050\n# LEGACY');

      expect(errors(), ['$pair/fixed.yaml: is valid, so it expects no code']);
    });

    test('a requirement with a pair and no fix', () {
      edit(repository, mapping, '  fix: Remove the key. To change the value, use a `converter`.\n', '');

      expect(errors(), ['explain: M3.5e has a pair and no fix']);
    });
  });

  group('the index', () {
    Map<String, dynamic> index() => jsonDecode(file(explainIndexPath).readAsStringSync()) as Map<String, dynamic>;

    test('of the repository is up to date, and a second run changes nothing', () {
      final before = file(explainIndexPath).readAsStringSync();

      expect(writeExplainIndex(repository), isEmpty);

      expect(file(explainIndexPath).readAsStringSync(), before);
    });

    test('has what a tool shows of a requirement', () {
      writeExplainIndex(repository);

      expect(index()['formatVersion'], 1);
      expect(index()['specification'], '1.0.0');
      expect(index()['requirements']['M3.5b'], {
        'title': 'Values from a closed side',
        'audience': 'author',
        'inShort': 'Every value that can come in needs a counterpart.',
        'fix': startsWith('Add the value to `members`'),
        'codes': ['RIALTO-P050'],
        'capabilities': ['mapping.enum'],
        'specification': 'spec/profiles/mapping.md#m3-presence-and-conversions',
        'handbook': [
          {'title': 'How do I map enum values?', 'link': 'handbook/mapping.md#how-do-i-map-enum-values'},
        ],
        'pair': {'broken': '$pair/broken.yaml', 'fixed': '$pair/fixed.yaml'},
      });
    });

    test('finds a capability only in the table of capabilities, and not in one of the keys of an operation', () {
      writeExplainIndex(repository);

      expect(
        file('spec/profiles/rest.md').readAsStringSync(),
        contains(RegExp(r'^\| `parameters` \|.*R1\.5', multiLine: true)),
      );
      expect(index()['requirements']['R1.5b']['capabilities'], isEmpty);
    });

    test('leaves out the fix and the pair that a requirement does not have', () {
      writeExplainIndex(repository);

      final requirement = index()['requirements']['M3.5a'] as Map<String, dynamic>;
      expect(requirement.keys, isNot(anyOf(contains('fix'), contains('pair'))));
      expect(requirement['codes'], isEmpty);
    });

    test('has the requirements of a code in the order of the table', () {
      writeExplainIndex(repository);

      expect(index()['codes']['RIALTO-P050'], {
        'inShort': 'An enum value or a union variant has no counterpart.',
        'requirements': ['M3.5', 'M3.5b', 'M3.5c', 'M3.5d', 'M3.5e', 'M3.5f', 'M3.10', 'M4.1'],
      });
    });

    test('is not written when an explanation is wrong', () {
      final before = file(explainIndexPath).readAsStringSync();
      edit(repository, mapping, 'audience: author', 'audience: reader');

      expect(writeExplainIndex(repository), hasLength(greaterThan(0)));

      expect(file(explainIndexPath).readAsStringSync(), before);
    });
  });
}
