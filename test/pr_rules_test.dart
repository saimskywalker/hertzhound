// Runs the lint-suppression step of .github/workflows/pr-rules.yml on a
// crafted pull request, to check that file names and lines from the PR are
// printed with workflow commands stopped.
@TestOn('vm && !windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The `run: |` script of the workflow step named [name], dedented.
String _stepScript(String workflow, String name) {
  final lines = File(workflow).readAsLinesSync();
  final start = lines.indexWhere((l) => l.trim() == '- name: $name');
  expect(start, isNonNegative, reason: 'no step "$name" in $workflow');
  final run = lines.indexWhere((l) => l.trim() == 'run: |', start);
  final indent = lines[run].indexOf('run:') + 2;
  final body = <String>[];
  for (final line in lines.skip(run + 1)) {
    if (line.trim().isNotEmpty &&
        line.length - line.trimLeft().length < indent) {
      break;
    }
    body.add(line.length > indent ? line.substring(indent) : '');
  }
  return body.join('\n');
}

/// An analyzer suppression, built so that this file does not contain one.
const _suppression = '// ${'ignore'}: unused_element';

void main() {
  test('PR file names cannot run workflow commands', () async {
    final tmp = Directory.systemTemp.createTempSync('hertzhound_pr_rules_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    File('${tmp.path}/files.json').writeAsStringSync(
      jsonEncode([
        {
          'filename': '::error title=Fake::x.dart',
          'patch': '@@ -0,0 +1 @@\n+$_suppression',
        },
        {'filename': 'analysis_options.yaml', 'patch': '+x'},
      ]),
    );
    final script = _stepScript(
      '.github/workflows/pr-rules.yml',
      'No lint suppressions (waive with suppression-ok)',
    );
    final result = await Process.run(
      'bash',
      ['-euo', 'pipefail', '-c', script],
      environment: {'RUNNER_TEMP': tmp.path},
    );

    expect(result.exitCode, 1, reason: '${result.stdout}${result.stderr}');
    final lines = const LineSplitter().convert('${result.stdout}');
    final stop = lines.indexWhere((l) => l.startsWith('::stop-commands::'));
    expect(stop, isNonNegative, reason: lines.join('\n'));
    final token = lines[stop].substring('::stop-commands::'.length);
    expect(token, hasLength(32));
    final resume = lines.indexOf('::$token::');
    expect(resume, greaterThan(stop));
    final printed = lines.sublist(stop + 1, resume);
    expect(printed, contains('::error title=Fake::x.dart: +$_suppression'));
    expect(printed, contains('analysis_options.yaml is changed'));
    expect(
      lines
          .take(stop)
          .followedBy(lines.skip(resume + 1))
          .where((l) => l.contains('Fake')),
      isEmpty,
    );
  });
}
