@TestOn('vm')
library;

import 'dart:io';

import 'package:test/test.dart';

/// The folders under lib/src, in order: a folder may import from itself and
/// from folders listed before it, never from one listed after it.
const _layers = ['domain', 'parsers', 'sniffing', 'reporting', 'io'];

/// Folders whose code never touches the file system, the network or the
/// process, so it runs unchanged on the web.
const _pure = {'domain', 'parsers', 'sniffing', 'reporting'};

final _directive = RegExp(r"^(?:import|export)\s+'([^']+)'", multiLine: true);

/// `lib/src/<path>` → its imports and exports, for every Dart file.
Map<String, List<String>> _directives(String root) => {
  for (final file in Directory(root).listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      file.path.substring(root.length + 1).replaceAll(r'\', '/'): [
        for (final m in _directive.allMatches(file.readAsStringSync()))
          m.group(1)!,
      ],
};

/// [relative] resolved against the folder of [from], both `/`-separated.
String _resolve(String from, String relative) {
  final parts = from.split('/')..removeLast();
  for (final part in relative.split('/')) {
    if (part == '..') {
      parts.removeLast();
    } else if (part != '.') {
      parts.add(part);
    }
  }
  return parts.join('/');
}

String? _layerOf(String path) {
  final first = path.split('/').first;
  return _layers.contains(first) && path.contains('/') ? first : null;
}

void main() {
  final src = _directives('lib/src');

  test('every file under lib/src sits in a known layer', () {
    expect([
      for (final file in src.keys)
        if (_layerOf(file) == null) file,
    ], isEmpty);
  });

  test('layers only import from the layers before them', () {
    final violations = [
      for (final MapEntry(key: file, value: uris) in src.entries)
        for (final uri in uris)
          if (!uri.contains(':'))
            if (_layerOf(_resolve(file, uri)) case final to?)
              if (_layers.indexOf(to) > _layers.indexOf(_layerOf(file)!))
                '$file imports ${_resolve(file, uri)}',
    ];
    expect(violations, isEmpty);
  });

  test('pure layers import no dart:io, dart:isolate or dart:ffi', () {
    final violations = [
      for (final MapEntry(key: file, value: uris) in src.entries)
        if (_pure.contains(_layerOf(file)))
          for (final uri in uris)
            if (const {'dart:io', 'dart:isolate', 'dart:ffi'}.contains(uri))
              '$file: $uri',
    ];
    expect(violations, isEmpty);
  });

  test('the web library exports nothing from io/', () {
    final web = _directives('lib')['hertzhound.dart']!;
    expect(web.where((uri) => uri.startsWith('src/io/')), isEmpty);
    expect(web, isNot(contains('dart:io')));
  });

  test('nothing in lib or bin opens a network connection', () {
    final network = RegExp(
      r'\b(HttpClient|HttpServer|Socket|RawSocket|WebSocket|SecureSocket|'
      r'RawDatagramSocket|ServerSocket)\b',
    );
    final hits = [
      for (final dir in ['lib', 'bin'])
        for (final file in Directory(dir).listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              network.hasMatch(file.readAsStringSync()))
            file.path,
    ];
    expect(hits, isEmpty);
  });

  test('only PlaybackAliases writes or deletes files', () {
    final writes = RegExp(
      r'\.(writeAs\w+|openWrite|copy|delete|rename|create)(Sync)?\(',
    );
    final hits = [
      for (final MapEntry(key: file, value: _) in src.entries)
        if (file != 'io/aliases.dart' &&
            writes.hasMatch(File('lib/src/$file').readAsStringSync()))
          file,
      if (writes.hasMatch(File('bin/hertzhound.dart').readAsStringSync()))
        'bin/hertzhound.dart',
    ];
    expect(hits, isEmpty);
  });
}
