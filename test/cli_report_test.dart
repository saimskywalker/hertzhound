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
      final shown = displayName('a\n::warning::x.wav');
      expect(shown.split('\n'), hasLength(1));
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
