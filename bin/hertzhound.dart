import 'dart:async';
import 'dart:io';

import 'package:hertzhound/hertzhound_io.dart';
import 'package:hertzhound/src/reporting/cli_report.dart';

/// Prints what each file's bytes say it is.
///
/// Exit code 0 when every name tells the truth, 1 when any extension lies,
/// 2 on a usage or I/O error.
Future<void> main(List<String> args) async {
  if (args.isEmpty || args.contains('-h') || args.contains('--help')) {
    stdout.writeln('usage: hertzhound <file> [<file> ...]');
    exitCode = args.isEmpty ? 2 : 0;
    return;
  }
  // A reader that goes away early (`hertzhound *.wav | head -1`) is an I/O
  // error: stop and exit with 2 instead of an unhandled exception.
  var outputClosed = false;
  unawaited(
    stdout.done.then<void>(
      (_) {},
      onError: (Object _) {
        outputClosed = true;
        exitCode = 2;
      },
    ),
  );
  var lies = false;
  var failed = false;
  for (final path in args) {
    if (outputClosed) return;
    try {
      final probe = await sniffFile(path);
      lies |= probe.extensionLies(path);
      stdout.writeln(describeFile(path, probe));
    } on FileSystemException catch (e) {
      failed = true;
      stderr.writeln('${displayName(path)}: ${e.message}');
    }
  }
  if (!outputClosed) exitCode = failed ? 2 : (lies ? 1 : 0);
}
