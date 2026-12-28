# hertzhound

**Find the real format and duration of an audio file from its bytes, not
its name.**

A WAV, FLAC or M4A with an `.mp3` name breaks playback in many Dart and
Flutter apps: a wrong duration, or silence. hertzhound reads the first few
KiB of the file, tells you what it really is, gives you the duration the
header declares, and can hand the player a correctly named copy. Pure Dart,
no dependencies, no decoder and no plugin.

[![pub version](https://img.shields.io/pub/v/hertzhound)](https://pub.dev/packages/hertzhound)
[![pub points](https://img.shields.io/pub/points/hertzhound)](https://pub.dev/packages/hertzhound/score)
[![CI](https://github.com/saimskywalker/hertzhound/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/saimskywalker/hertzhound/actions/workflows/ci.yml)
[![Dart](https://img.shields.io/badge/dart-%E2%89%A5%203.8-0175C2?logo=dart)](https://dart.dev/get-dart)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/saimskywalker/hertzhound/blob/main/LICENSE)

![Dart VM](https://img.shields.io/badge/Dart%20VM-tested-0175C2)
![web](https://img.shields.io/badge/web-tested%20in%20Chrome-4285F4)
![dependencies: none](https://img.shields.io/badge/dependencies-none-success)
![network: none](https://img.shields.io/badge/network-none-success)
![status: maintenance](https://img.shields.io/badge/status-maintenance-lightgrey)

![hertzhound in a terminal: a WAV and a FLAC named .mp3 are flagged, with their real formats and durations](https://raw.githubusercontent.com/saimskywalker/hertzhound/main/doc/images/terminal.png)

<sub>The command-line tool on synthetic test files from `test/support/writers.dart`, renamed the way users and chat apps rename them.</sub>

[Install](#install) · [What it reads](#what-it-reads) · [Command line](#command-line) · [Your data](#your-data) · [Upgrading](#coming-from-imaji_audio_sniff) · [Contributing](#contributing)

**Status:** in maintenance. Bug reports and pull requests for bugs, tests
and docs are reviewed; new features are on hold.

## Why

- A local file shows a wildly wrong duration (a six-minute song as 46:26) or
  plays silence on the device, while it plays fine on a desktop.
- The file is a WAV, FLAC or M4A with an `.mp3` name, or no extension.
  `just_audio`, ExoPlayer/Media3 and AVPlayer let the extension choose the
  demuxer, so the wrong one reads it
  ([details](https://github.com/saimskywalker/hertzhound/blob/main/doc/faq.md#the-symptom-and-why-it-happens)).

## Install

```sh
dart pub add hertzhound    # or: flutter pub add hertzhound
```

Needs Dart 3.8 or newer. `package:hertzhound/hertzhound.dart` uses no
`dart:io`, so it also works on the web; CI runs the tests on the Dart VM on
Linux and in Chrome. The file helpers in
`package:hertzhound/hertzhound_io.dart` need `dart:io`.

```dart
import 'package:hertzhound/hertzhound_io.dart';

final probe = await sniffFile('take_03.mp3');

probe.format;                       // AudioFormat.wav
probe.duration;                     // 0:00:00.250000, from the header
probe.isDurationExact;              // true
probe.extensionLies('take_03.mp3'); // true: it is really a .wav
probe.format.mimeType;              // audio/wav
```

For bytes you already hold (on the web too), call
`sniffBytes(firstBytes, fileLength: totalSize)`. `sniffReader` takes your own
random access, such as HTTP range requests, and `sniffStream` a forward-only
stream. The [API guide](https://github.com/saimskywalker/hertzhound/blob/main/doc/api.md)
lists them all.

### Fix playback in Flutter with just_audio

```dart
import 'package:hertzhound/hertzhound_io.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

final aliases = PlaybackAliases(
  '${(await getTemporaryDirectory()).path}/hertzhound',
);
await aliases.clear(); // once at startup: removes copies a crash left behind

final playable = await aliases.prepare(pickedPath, name: pickedDisplayName);
await player.setFilePath(playable.path);
// Prefer the header's duration; fall back to the player's.
final duration = playable.probe.duration ?? player.duration;
// ...when done with this track:
await aliases.release(playable);
```

`prepare` copies only when the name would mislead the player, never touches
the original, and caps the copy size (512 MiB by default). It deletes only
its own copies in its own folder. Give it a folder only your app can write
to (see [Your data](#your-data)).

## What it reads

| Format | Detected by | Duration from |
|---|---|---|
| WAV, RF64, BW64 | `RIFF`/`RF64`/`BW64` + `WAVE` | `data` size (or `fact`) and the format chunk |
| FLAC | `fLaC`, also after ID3v2 tags | STREAMINFO total samples |
| MP3 | a Layer III frame confirmed by the next one | Xing/Info or VBRI frame count; otherwise a bitrate estimate |
| AIFF / AIFF-C | `FORM` + `AIFF`/`AIFC` | `COMM` frames (packets for `ima4` and MACE) |
| M4A / MP4 / MOV | `ftyp` (image brands excluded) or a leading `moov` | `mvhd`, including `moov` at the end and fragmented files |

Every duration carries its accuracy:
![exact](https://img.shields.io/badge/-exact-2ea44f) counts the header
declares ·
![estimated](https://img.shields.io/badge/-estimated-bf8700) a byte-rate
figure for an MP3 without a VBR header or a compressed WAV without `fact` ·
`null` when the header cannot say, never a guess reported as exact.

- Header parsing only: no decoder, no plugin, no platform channel.
- Never throws on bad bytes; unknown bytes give `AudioFormat.unknown`.
- Bounded reads: a few KiB for most files and never more than a few MiB,
  whatever the file claims about itself. CI fuzzes the parsers on every
  build.
- Not supported: Ogg, raw AAC (ADTS), AMR, CAF, WebM/Matroska, WMA, MP1/MP2.

[doc/formats.md](https://github.com/saimskywalker/hertzhound/blob/main/doc/formats.md)
lists the edge cases each parser handles.

## Command line

```sh
dart pub global activate hertzhound
hertzhound ~/Downloads/*.mp3
```

On synthetic test files with misleading names:

```text
$ hertzhound take_03.mp3 voice_note.mp3 song.mp3 interview.m4a
take_03.mp3
  format:   wav / pcm
  duration: 0:00:00.250000 (exact)
  WARNING:  the extension lies; this is a .wav file

voice_note.mp3
  format:   flac / flac
  duration: 0:00:03.500000 (exact)
  WARNING:  the extension lies; this is a .flac file

song.mp3
  format:   mp3 / mp3
  duration: 0:00:00.992653 (exact)
  notes:    id3v2Tag

interview.m4a
  format:   m4a / alac
  duration: 0:00:07.000000 (exact)
```

For scripts, `--json` prints one object per file, one per line
([fields](https://github.com/saimskywalker/hertzhound/blob/main/doc/api.md#--json)):

```text
$ hertzhound --json take_03.mp3
{"path":"take_03.mp3","format":"wav","codec":"pcm","durationMicroseconds":250000,"durationAccuracy":"exact","extensionLies":true,"notes":[]}
```

`--version` prints the version, and `--` ends the options, for names that
start with a dash.

| Exit code | Meaning |
|:---:|---|
| `0` | No extension lies (a name without one, or bytes it does not recognise, is not a lie), `--help` or `--version` |
| `1` | At least one extension lies |
| `2` | A file cannot be read (missing, a folder, no permission, a named pipe), no arguments, or the output was closed early |

A read error is printed on stderr as `<name>: <reason>` (with `--json`, on
stdout as an object with `path` and `error`) and wins over a lie.

## Your data

- **Offline.** No network requests and no telemetry, in the library or the
  command line. `test/architecture_test.dart` fails if code that opens a
  connection is added.
- **Reads only what you pass it.** `sniffFile` reads the parts of the header
  the parsers need. `PlaybackAliases` reads the whole file to copy it.
- **Writes only in the folder you give `PlaybackAliases`**, and deletes only
  files there that carry its own name pattern; it refuses any other path.
  Copies keep the original's permissions. Use a folder only your app can
  write to: on Linux, `Directory.systemTemp` (and so
  `PlaybackAliases.inSystemTemp()`) is usually `/tmp`, where another user
  could create the folder first and delete or replace the copies.
- **File names cannot steer your terminal or CI.** The command line prints
  control characters, escape sequences and bidirectional-text controls in a
  name as `\n`, `\u{1b}`, `\u{202e}` and so on, and escapes a leading
  `::` and any `##[`, so a downloaded file's name cannot fake an extension
  on screen or run GitHub Actions workflow commands. `--json` output is
  plain ASCII.

Report a security problem privately, as
[SECURITY.md](https://github.com/saimskywalker/hertzhound/blob/main/SECURITY.md)
describes.

## Coming from imaji_audio_sniff

`hertzhound` is the same code under a new name. Replace the dependency and
update these names:

| imaji_audio_sniff | hertzhound |
|---|---|
| `package:imaji_audio_sniff/imaji_audio_sniff.dart` | `package:hertzhound/hertzhound.dart` |
| `package:imaji_audio_sniff/imaji_audio_sniff_io.dart` | `package:hertzhound/hertzhound_io.dart` |
| CLI `imaji_audio_sniff` | CLI `hertzhound` |
| `PlaybackAliases.inSystemTemp` default folder `imaji_audio_sniff_playback` | `hertzhound_playback` |
| Playback copies named `imaji-<run>-<n>.<ext>` | `hertzhound-<run>-<n>.<ext>` |

`PlaybackAliases.clear()` removes only files with the new prefix, so delete
an old folder's leftover copies yourself, or point the new instance at a new
folder.

## Contributing

The package is in maintenance, so the open work is bugs, tests and docs. A
file whose format or duration comes out wrong is the most useful report of
all; describe its layout or attach only its header
(`head -c 4096 suspect.wav | xxd`), never copyrighted audio.

[![good first issue](https://img.shields.io/github/issues/saimskywalker/hertzhound/good%20first%20issue?label=good%20first%20issue&color=7057ff)](https://github.com/saimskywalker/hertzhound/issues?q=is%3Aopen+label%3A%22good+first+issue%22+label%3Aaccepted)
[![bug](https://img.shields.io/github/issues/saimskywalker/hertzhound/bug?label=bug&color=d73a4a)](https://github.com/saimskywalker/hertzhound/issues?q=is%3Aopen+label%3Abug+label%3Aaccepted)
[![documentation](https://img.shields.io/github/issues/saimskywalker/hertzhound/documentation?label=documentation&color=0075ca)](https://github.com/saimskywalker/hertzhound/issues?q=is%3Aopen+label%3Adocumentation+label%3Aaccepted)

### Pick something

| Label | What it means |
|---|---|
| `good first issue` | Small and self-contained. The issue names the files to touch and says when it is done. |
| `bug` | Something reads a file wrongly or the command line misbehaves. Comes with a reproduction. |
| `documentation` | Docs and examples. Often no Dart needed. |
| `help wanted` | Bigger, or needs some audio-format background. Ask in the issue if anything is unclear. |
| `accepted` | Ready to work on. Only issues with this label can be closed by a pull request. |

Comment on the issue before you start, so two people do not do the same
work.

### Make the change

```sh
git clone https://github.com/<you>/hertzhound && cd hertzhound
dart pub get
dart run bin/hertzhound.dart test/fixtures/ima4_stereo_8k.aifc   # see it work
dart format . && dart analyze --fatal-infos && dart test        # before a PR
```

### What a pull request needs

The `PR rules` check enforces the first four:

- **`Closes #N`** pointing at an `accepted` issue, one issue per pull
  request.
- **A test** for every change under `lib/` or `bin/`. A bug fix comes with a
  test that fails without it, and a new file layout with a synthetic builder
  in `test/support/writers.dart`.
- **At most 400 changed lines**, and no `// ignore:` or changes to
  `analysis_options.yaml`.
- **At most 2 open pull requests** per person.
- **Specifications, not memory.** Field offsets and factors cite the public
  spec; parsers never throw on input and every read stays bounded.
- **AI use is fine.** Say which tool and model in the template's "AI use"
  section, write the description yourself, and make sure you understand
  every line you submit.

[CONTRIBUTING.md](https://github.com/saimskywalker/hertzhound/blob/main/CONTRIBUTING.md)
has the full rules and the source layout, and
[AGENTS.md](https://github.com/saimskywalker/hertzhound/blob/main/AGENTS.md)
is the brief to give a coding agent.

### What you can expect

A reply on new issues and pull requests within 3 days, and a review within
7 days of the checks going green. If that slips, a comment pinging the
maintainer is welcome.

Please follow the
[code of conduct](https://github.com/saimskywalker/hertzhound/blob/main/CODE_OF_CONDUCT.md).

## Trademarks

Android, Dart and Flutter are trademarks of Google LLC, and Apple is a
trademark of Apple Inc. This project is not affiliated with or endorsed by
either; the names only say which players and platforms it is about.

## License

MIT © saimskywalker. See [LICENSE](https://github.com/saimskywalker/hertzhound/blob/main/LICENSE).
