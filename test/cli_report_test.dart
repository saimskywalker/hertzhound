import 'dart:convert';

import 'package:hertzhound/hertzhound.dart';
import 'package:hertzhound/src/reporting/cli_report.dart';
import 'package:test/test.dart';

import 'support/build.dart';

void main() {
  group('displayName', () {
    test('ordinary names are unchanged', () {
      for (final name in [
        'take_03.mp3',
        'dir/sub dir/song.wav',
        r'C:\Users\someone\Music\song.wav',
        'música/canción.flac',
        'a::b.wav',
        'no extension',
      ]) {
        expect(displayName(name), name);
      }
    });

    test('control characters and escape sequences are spelled out', () {
      expect(displayName('a\nb\rc\td.wav'), r'a\nb\rc\td.wav');
      expect(
        displayName('\x1b[31mred\x1b[0m.wav'),
        r'\u{1b}[31mred\u{1b}[0m.wav',
      );
      expect(displayName('nul\x00.wav'), r'nul\u{0}.wav');
      expect(displayName('del\x7f.wav'), r'del\u{7f}.wav');
      expect(displayName('csi\u009b2J.wav'), r'csi\u{9b}2J.wav');
      expect(displayName('ls\u2028x.wav'), r'ls\u{2028}x.wav');
    });

    test('bidirectional controls cannot fake an extension', () {
      // Displays as "songmp3.wav" in a bidi-aware terminal.
      expect(displayName('song\u202Evaw.mp3'), r'song\u{202e}vaw.mp3');
      expect(displayName('a\u2066b\u2069.wav'), r'a\u{2066}b\u{2069}.wav');
    });

    test('a GitHub Actions workflow command cannot start a line', () {
      expect(displayName('::error::x.wav'), r'\u{3a}:error::x.wav');
      expect(displayName('  ::add-mask::x.wav'), r'  \u{3a}:add-mask::x.wav');
      expect(displayName('\u00a0\u3000::error::x.wav'), contains(r'\u{3a}:'));
      final shown = displayName('a\n::warning::x.wav');
      expect(shown.split('\n'), hasLength(1));
    });
  });

  test('a ##[command] cannot appear anywhere in the text', () {
    expect(displayName('##[error]x.wav'), r'\u{23}#[error]x.wav');
    expect(displayName('a ##[b]##[c].wav'), r'a \u{23}#[b]\u{23}#[c].wav');
    expect(displayName('###[error]x.wav'), isNot(contains('##[')));
    expect(displayName('take #1 ##2 [live].wav'), 'take #1 ##2 [live].wav');
    const probe = AudioProbe(format: AudioFormat.aifc, codec: '##[e');
    expect(describeFile('a.aifc', probe), isNot(contains('##[')));
  });

  group('JSON lines', () {
    final wav = sniffBytes(simpleWav());

    test('hold every documented field', () {
      expect(jsonDecode(describeFileJson('take_03.mp3', wav)), {
        'path': 'take_03.mp3',
        'format': 'wav',
        'codec': 'pcm',
        'durationMicroseconds': wav.duration!.inMicroseconds,
        'durationAccuracy': 'exact',
        'extensionLies': true,
        'notes': <String>[],
      });
      expect(jsonDecode(describeFileJson('x.mp3', AudioProbe.unknown)), {
        'path': 'x.mp3',
        'format': 'unknown',
        'codec': null,
        'durationMicroseconds': null,
        'durationAccuracy': null,
        'extensionLies': false,
        'notes': <String>[],
      });
    });

    test('are printable ASCII and give any path back unchanged', () {
      for (final path in [
        r'C:\Users\someone\"quoted".wav',
        'a\nb\rc\td\x00\x1b[2J\x7f\u009b.wav',
        'música/曲/🎵.flac',
        'song\u202Evaw.mp3',
        'ls\u2028x.wav',
        'lone\uD800.wav',
        '##[error]a ###[b] \\##[c].wav',
      ]) {
        for (final line in [
          describeFileJson(path, wav),
          describeErrorJson(path, 'Cannot open file'),
        ]) {
          expect(line, matches(RegExp(r'^[\x20-\x7e]+$')));
          expect(line, isNot(contains('##[')));
          expect((jsonDecode(line) as Map)['path'], path);
        }
      }
    });
  });

  group('describeFile', () {
    final wav = sniffBytes(simpleWav());

    test('prints the block the README shows', () {
      expect(
        describeFile('take_03.mp3', wav),
        'take_03.mp3\n'
        '  format:   wav / pcm\n'
        '  duration: ${wav.duration} (exact)\n'
        '  WARNING:  the extension lies; this is a .wav file\n',
      );
    });

    test('a hostile name stays on its own line', () {
      final block = describeFile('x\n::error::fake.mp3', wav);
      expect(
        block.split('\n').where((l) => l.trimLeft().startsWith('::')),
        isEmpty,
      );
      expect(block, contains('WARNING'));
    });
  });
}
