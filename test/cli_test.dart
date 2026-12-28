@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:hertzhound/src/reporting/version.dart';
import 'package:test/test.dart';

import 'support/build.dart';

final String _cli = File('bin/hertzhound.dart').absolute.path;

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('hertzhound_cli_');
    for (final name in ['honest.wav', 'liar.mp3', '--json']) {
      File('${tmp.path}/$name').writeAsBytesSync(simpleWav());
    }
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<ProcessResult> run(List<String> args) => Process.run(
    Platform.resolvedExecutable,
    [_cli, ...args],
    workingDirectory: tmp.path,
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  ).timeout(const Duration(minutes: 1));

  List<Object?> jsonLines(ProcessResult result) => [
    for (final line in const LineSplitter().convert(result.stdout as String))
      jsonDecode(line),
  ];

  test('no arguments: usage and exit 2', () async {
    final result = await run([]);
    expect(result.stdout, startsWith('usage: hertzhound'));
    expect(result.exitCode, 2);
  });

  test('--help: usage and exit 0', () async {
    for (final flag in ['--help', '-h']) {
      final result = await run([flag]);
      expect(result.stdout, startsWith('usage: hertzhound'));
      expect(result.exitCode, 0);
    }
  });

  test('--version prints the version in pubspec.yaml', () async {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version: (\S+)$',
      multiLine: true,
    ).firstMatch(pubspec)![1];
    expect(packageVersion, version);
    final result = await run(['--version']);
    expect((result.stdout as String).trim(), version);
    expect(result.exitCode, 0);
  });

  test('a correctly named file: exit 0 and no warning', () async {
    final result = await run(['honest.wav']);
    expect(result.stdout, contains('format:   wav / pcm'));
    expect(result.stdout, isNot(contains('WARNING')));
    expect(result.stderr, isEmpty);
    expect(result.exitCode, 0);
  });

  test('a lying extension: WARNING and exit 1', () async {
    final result = await run(['liar.mp3', 'honest.wav']);
    expect(
      result.stdout,
      contains('WARNING:  the extension lies; this is a .wav file'),
    );
    expect(result.exitCode, 1);
  });

  test('an unreadable file: stderr and exit 2, even with a lie', () async {
    final result = await run(['gone.wav', 'liar.mp3']);
    expect(result.stderr, contains('gone.wav: Cannot open file'));
    expect(result.stdout, contains('WARNING'));
    expect(result.exitCode, 2);
  });

  group('--json', () {
    test('prints one object per file, in order', () async {
      final result = await run(['--json', 'liar.mp3', 'honest.wav']);
      expect(jsonLines(result), [
        {
          'path': 'liar.mp3',
          'format': 'wav',
          'codec': 'pcm',
          'durationMicroseconds': isA<int>(),
          'durationAccuracy': 'exact',
          'extensionLies': true,
          'notes': <Object?>[],
        },
        allOf(
          containsPair('path', 'honest.wav'),
          containsPair('extensionLies', false),
        ),
      ]);
      expect(result.exitCode, 1);
      expect((await run(['honest.wav', '--json'])).exitCode, 0);
    });

    test('an unreadable file is an error object and exit 2', () async {
      final result = await run(['--json', 'gone.wav', '.', 'liar.mp3']);
      expect(jsonLines(result), [
        {'path': 'gone.wav', 'error': startsWith('Cannot open file')},
        {'path': '.', 'error': isA<String>()},
        containsPair('extensionLies', true),
      ]);
      expect(result.stderr, isEmpty);
      expect(result.exitCode, 2);
    });

    test('hostile names come back unchanged', () async {
      const names = ['a "b"\\\n::error::x.wav', 'música\u202E.wav'];
      for (final name in names) {
        File('${tmp.path}/$name').writeAsBytesSync(simpleWav());
      }
      final result = await run(['--json', ...names]);
      expect([for (final o in jsonLines(result)) (o! as Map)['path']], names);
      expect(result.exitCode, 0);
    }, testOn: '!windows');

    test('without files: nothing on stdout and exit 2', () async {
      final result = await run(['--json']);
      expect(result.stdout, isEmpty);
      expect(result.stderr, startsWith('usage: hertzhound'));
      expect(result.exitCode, 2);
    });
  });

  test('-- makes a name that looks like an option a file', () async {
    final result = await run(['--', '--json']);
    expect(result.stdout, startsWith('--json\n  format:   wav / pcm'));
    expect(result.exitCode, 0);
  });

  group('a reader that is already gone gives exit 2, not a crash:', () {
    // `sleep` keeps the writer behind the reader, so the pipe is closed by
    // the time the tool prints.
    Future<ProcessResult> closed(String redirect, List<String> args) =>
        Process.run('bash', [
          '-c',
          '{ sleep 1; "\$@" $redirect; echo "exit \$?" >&3; } 3>code | true; '
              'cat code',
          'bash',
          Platform.resolvedExecutable,
          _cli,
          ...args,
        ], workingDirectory: tmp.path).timeout(const Duration(minutes: 1));

    for (final (name, redirect, args) in [
      ('stdout, usage', '', ['--help']),
      ('stdout, version', '', ['--version']),
      ('stdout, one file', '', ['honest.wav']),
      ('stdout, JSON', '', ['--json', 'honest.wav']),
      ('stderr, read error', '2>&1 >/dev/null', ['gone.wav']),
    ]) {
      test(name, () async {
        final result = await closed(redirect, args);
        expect(result.stdout, 'exit 2\n', reason: '${result.stderr}');
        expect(result.stderr, isNot(contains('Unhandled exception')));
      });
    }
  }, testOn: '!windows');
}
