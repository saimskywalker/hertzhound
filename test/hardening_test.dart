// Hostile names, special files and early-closing readers: the command-line
// tool and the file helpers must answer cleanly, never hang, never crash,
// and never let a file name write to the terminal or the CI log.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:hertzhound/hertzhound_io.dart';
import 'package:test/test.dart';

import 'support/build.dart';

final String _cli = File('bin/hertzhound.dart').absolute.path;

Future<ProcessResult> _run(List<String> args, String cwd) => Process.run(
  Platform.resolvedExecutable,
  [_cli, ...args],
  workingDirectory: cwd,
).timeout(const Duration(minutes: 1));

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('hertzhound_hard_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  group('file names in the output', () {
    test('cannot inject workflow commands or terminal escapes', () async {
      final names = [
        '::error title=fake::x.mp3',
        'a\n::warning::injected.wav',
        'esc\x1b[2Jclear.wav',
      ];
      for (final name in names) {
        File('${tmp.path}/$name').writeAsBytesSync(simpleWav());
      }
      final result = await _run([...names, 'b\n::error::gone.wav'], tmp.path);
      final out = '${result.stdout}${result.stderr}';
      final commands = const LineSplitter()
          .convert(out)
          .where((line) => line.trimLeft().startsWith('::'));
      expect(commands, isEmpty, reason: out);
      expect(out, isNot(contains('\x1b')));
      expect(result.stdout, contains(r'\u{3a}:error title=fake::x.mp3'));
      expect(result.stdout, contains(r'a\n::warning::injected.wav'));
      expect(
        result.stderr,
        contains(r'b\n::error::gone.wav: Cannot open file'),
      );
      expect(result.exitCode, 2);
    });
  }, testOn: '!windows');

  group('named pipes', () {
    late String fifo;

    setUp(() {
      fifo = '${tmp.path}/voice.wav';
      final made = Process.runSync('mkfifo', [fifo]);
      expect(made.exitCode, 0, reason: '${made.stderr}');
    });

    test(
      'sniffFile and sniffFileSync refuse a FIFO instead of waiting',
      () async {
        await expectLater(
          sniffFile(fifo).timeout(const Duration(seconds: 10)),
          throwsA(isA<FileSystemException>()),
        );
        expect(() => sniffFileSync(fifo), throwsA(isA<FileSystemException>()));
      },
    );

    test('the CLI reports a FIFO and exits with 2', () async {
      final result = await _run(['voice.wav'], tmp.path);
      expect(result.stderr, contains('voice.wav: Cannot open a pipe'));
      expect(result.exitCode, 2);
    });
  }, testOn: '!windows');

  test('a reader that closes early ends the run with 2, not a crash', () async {
    final wav = '${tmp.path}/a.wav';
    File(wav).writeAsBytesSync(simpleWav());
    final process = await Process.start(Platform.resolvedExecutable, [
      _cli,
      ...List.filled(2000, wav),
    ]);
    final stderrText = process.stderr.transform(utf8.decoder).join();
    await process.stdout.first; // cancels the subscription: the pipe closes
    final code = await process.exitCode.timeout(const Duration(minutes: 1));
    expect(await stderrText, isNot(contains('Unhandled exception')));
    expect(code, 2);
  });
}
