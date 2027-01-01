import 'dart:io';

import 'package:rialto_spec_tools/explain.dart';

/// Writes the index of the explanations: `dart run tools/bin/explain_index.dart [<repository>]`. Without an argument it
/// writes in the repository this script is in. The exit code is 1 when an explanation or a pair is wrong, and then
/// nothing is written.
void main(List<String> arguments) {
  final root = arguments.isEmpty ? Directory.fromUri(Platform.script.resolve('../../')) : Directory(arguments.first);

  final errors = writeExplainIndex(root);
  if (errors.isEmpty) {
    stdout.writeln('written: $explainIndexPath');
    return;
  }

  errors.forEach(stdout.writeln);
  exitCode = 1;
}
