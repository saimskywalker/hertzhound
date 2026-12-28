# Changelog

## 0.2.0

The library API is unchanged, and so is the command line's text output for
ordinary file names. `--json`,
`--version` and `--` used to be read as file names; to check a file with
such a name, write `./--json` or put it after `--`.

### Added

- `hertzhound --json` prints one JSON object per file, one per line, for
  scripts and CI. A file that cannot be read gives an object with `path` and
  `error`. The exit codes are the same as without it (#3).
- `hertzhound --version` prints the package version (#2).
- `--` ends the options, so `hertzhound -- *` checks every file even when a
  name looks like an option.

### Fixed

- The command line exits with 2 instead of crashing (exit code 255) when
  stderr is closed early, or stdout is while it prints the usage text.

### Security

- `##[` in a file name is printed as `\u{23}#[`, and as `\u0023#[` with
  `--json`. GitHub Actions runs `##[command]` anywhere in a log line, not
  only at its start like `::command::`, so a file named
  `x ##[error]fake.wav` could add a fake annotation.

### Tests

- `test/cli_test.dart` runs the command line and checks its output and
  exit codes (#1).

## 0.1.1

Bug and security fixes. The public API, the parsers' results and the
command line's output for ordinary file names are unchanged.

### Fixed

- `sniffFile` and `sniffFileSync` throw a `FileSystemException` ("Cannot
  open a pipe") for a named pipe (FIFO) instead of waiting forever for a
  writer. The command line reports it like any unreadable file, with exit
  code 2. Before, `hertzhound *` hung on a folder holding a FIFO, and
  `cat x.wav | hertzhound /dev/stdin` printed `format: unknown`.
- The command line no longer crashes with an unhandled exception (exit code
  255) when its reader goes away early, as in `hertzhound *.wav | head -1`.
  It stops and exits with 2.

### Security and privacy

- The command line prints file names safely. Control characters, terminal
  escape sequences and bidirectional-text controls in a name are shown as
  `\n`, `\u{1b}`, `\u{202e}` and so on, and a name that starts with `::`
  is shown as `\u{3a}:...`. Before, a downloaded file's name could change
  the terminal, fake its extension on screen (`song\u{202e}vaw.mp3` displays
  as `song3pm.wav`), or run GitHub Actions workflow commands such as
  `::error::` or `::add-mask::` in a CI log.
- The `PR rules` workflow printed pull request file names and diff lines
  unescaped in its lint-suppression step, so a file named
  `::error title=Fake::x.dart` ran as a workflow command. It now prints them
  with workflow commands stopped, and `test/pr_rules_test.dart` runs that
  step on a crafted pull request.
- `test/architecture_test.dart` fails if code outside `lib/src/io/` imports
  `dart:io`, if anything in `lib/` or `bin/` opens a network connection, or
  if anything but `PlaybackAliases` writes or deletes files.

### Docs

- README rewritten: what it reads, the command line and its exit codes,
  "Your data", library use and contributing.
- `PlaybackAliases`: use a folder only your app can write to. On Linux,
  `Directory.systemTemp` is usually `/tmp`, which every user can write to.
- `doc/formats.md` no longer asks for pull requests adding formats, since
  new features are on hold.
- AGENTS.md and CONTRIBUTING.md describe the source layout: `domain/`,
  `parsers/`, `sniffing/`, `reporting/` and `io/` under `lib/src/`.

## 0.1.0

- First release under the new name; successor of imaji_audio_sniff.
  Renames are listed in the README under "Coming from imaji_audio_sniff".
