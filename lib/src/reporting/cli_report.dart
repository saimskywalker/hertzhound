import 'dart:convert';

import '../domain/types.dart';

/// The block the command-line tool prints for the file at [path]: the name,
/// then the format, duration, a warning when the extension lies, and any
/// notes, each on its own line and ending with a newline.
String describeFile(String path, AudioProbe probe) {
  final lie = probe.extensionLies(path);
  final duration = probe.duration == null
      ? 'unknown'
      : '${probe.duration} (${probe.durationAccuracy!.name})';
  return '${displayName(path)}\n'
      '  format:   ${probe.format.name}${probe.codec == null ? '' : ' / ${displayName(probe.codec!)}'}\n'
      '  duration: $duration\n'
      '${lie ? '  WARNING:  the extension lies; this is a .${probe.format.extension} file\n' : ''}'
      '${probe.notes.isEmpty ? '' : '  notes:    ${probe.notes.map((n) => n.name).join(', ')}\n'}';
}

/// The line `--json` prints for the file at [path]: one JSON object.
String describeFileJson(String path, AudioProbe probe) => _jsonLine({
  'path': path,
  'format': probe.format.name,
  'codec': probe.codec,
  'durationMicroseconds': probe.duration?.inMicroseconds,
  'durationAccuracy': probe.durationAccuracy?.name,
  'extensionLies': probe.extensionLies(path),
  'notes': [for (final note in probe.notes) note.name],
});

/// The line `--json` prints for a file at [path] that cannot be read.
String describeErrorJson(String path, String error) =>
    _jsonLine({'path': path, 'error': error});

/// [value] as ASCII-only JSON. A reader gets the exact path back, whatever
/// the console's code page, and no control or bidirectional character
/// reaches the terminal. `##[`, which can only occur inside a string, is
/// escaped for the reason [displayName] gives.
String _jsonLine(Map<String, Object?> value) => jsonEncode(value)
    .replaceAllMapped(
      _notPrintableAscii,
      (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
    )
    .replaceAll('##[', r'\u0023#[');

final _notPrintableAscii = RegExp(r'[^\x20-\x7e]');

/// [name] made safe to print as the start of a line in a terminal or a CI
/// log.
///
/// File names come from wherever the files came from, so they are not
/// trusted. Control characters (newlines and terminal escape sequences among
/// them), Unicode line separators and bidirectional-text controls, which can
/// make `song.wav` display as something else, are printed as `\n`, `\r`,
/// `\t` or `\u{...}`. A name that starts with `::` (after any spaces) has its
/// first colon printed as `\u{3a}`, because GitHub Actions runs such a log
/// line as a workflow command. It also runs `##[command]` anywhere in a line,
/// so `##[` is printed as `\u{23}#[`. Every other name is printed unchanged.
String displayName(String name) {
  final out = StringBuffer();
  for (final rune in name.runes) {
    if (!_unsafe(rune)) {
      out.writeCharCode(rune);
      continue;
    }
    out.write(switch (rune) {
      0x0A => r'\n',
      0x0D => r'\r',
      0x09 => r'\t',
      _ => '\\u{${rune.toRadixString(16)}}',
    });
  }
  final shown = out.toString().replaceAll('##[', r'\u{23}#[');
  final indent = shown.length - shown.trimLeft().length;
  if (shown.startsWith('::', indent)) {
    return '${shown.substring(0, indent)}\\u{3a}${shown.substring(indent + 1)}';
  }
  return shown;
}

bool _unsafe(int rune) =>
    rune < 0x20 ||
    (rune >= 0x7F && rune <= 0x9F) ||
    rune == 0x061C ||
    rune == 0x200E ||
    rune == 0x200F ||
    rune == 0x2028 ||
    rune == 0x2029 ||
    (rune >= 0x202A && rune <= 0x202E) ||
    (rune >= 0x2066 && rune <= 0x2069);
