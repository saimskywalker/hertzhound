import 'dart:async';
import 'dart:io';

import 'package:hertzhound/hertzhound_io.dart';
import 'package:hertzhound/src/reporting/cli_report.dart';
import 'package:hertzhound/src/reporting/version.dart';

const _usage = '''
usage: hertzhound [--json] [--] <file> [<file> ...]

  --json      print one JSON object per file, one per line
  --version   print the version
  -h, --help  show this help
  --          treat everything after it as a file name''';

/// Prints what each file's bytes say it is.
///
/// Exit code 0 when every name tells the truth, 1 when any extension lies,
/// 2 on a usage or I/O error.
Future<void> main(List<String> args) async {
  // A reader that goes away early (`hertzhound *.wav | head -1`) is an I/O
  // error: stop and exit with 2 instead of an unhandled exception.
  var outputClosed = false;
  for (final sink in [stdout, stderr]) {
    unawaited(
      sink.done.then<void>(
        (_) {},
        onError: (Object _) {
          outputClosed = true;
          exitCode = 2;
        },
      ),
    );
  }

  final end = args.indexOf('--');
  final options = end < 0 ? args : args.sublist(0, end);
  if (options.contains('-h') || options.contains('--help')) {
    stdout.writeln(_usage);
    return;
  }
  if (options.contains('--version')) {
    stdout.writeln(packageVersion);
    return;
  }
  final json = options.contains('--json');
  final paths = [
    ...options.where((arg) => arg != '--json'),
    if (end >= 0) ...args.sublist(end + 1),
  ];
  if (paths.isEmpty) {
    (json ? stderr : stdout).writeln(_usage);
    exitCode = 2;
    return;
  }

  var lies = false;
  var failed = false;
  for (final path in paths) {
    if (outputClosed) return;
    try {
      final probe = await sniffFile(path);
      lies |= probe.extensionLies(path);
      stdout.writeln(
        json ? describeFileJson(path, probe) : describeFile(path, probe),
      );
    } on FileSystemException catch (e) {
      failed = true;
      if (json) {
        stdout.writeln(describeErrorJson(path, e.message));
      } else {
        stderr.writeln('${displayName(path)}: ${e.message}');
      }
    }
  }
  if (!outputClosed) exitCode = failed ? 2 : (lies ? 1 : 0);
}
