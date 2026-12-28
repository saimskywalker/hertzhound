# Security policy

## Supported versions

Fixes land on the latest minor release only.

| Version | Supported |
|---|---|
| 0.2.x | Yes |
| Older | No |

## Reporting a vulnerability

`hertzhound` reads bytes from files it cannot trust. Every read is
meant to be bounded and no input is meant to throw, so a crafted file that
makes it hang, read without bound, allocate excessively, or throw is a
security problem.

Please report privately: open this repository's **Security** tab and choose
**Report a vulnerability**. This creates a private advisory that only you and
the maintainer can see.

Do **not** open a public issue, pull request or discussion for a
vulnerability.

Useful things to include:

- the package version, `dart --version`, and whether it happens on the VM,
  on the web, or both
- the API you called (for example `sniffBytes`, a file helper, or the CLI)
- the smallest input that reproduces it, as a hex dump or a short Dart
  snippet that builds the bytes; never copyrighted audio
- what an attacker could achieve, and any fix you have in mind

## What hertzhound reads, writes and sends

- It reads only the files you pass it: the parts of the header the parsers
  need, or the whole file when `PlaybackAliases` copies it. `clear()` also
  lists the `PlaybackAliases` folder.
- It writes and deletes files only through `PlaybackAliases`, and only in
  the folder you give it. Give it a folder only your app can write to; on
  Linux, the system temporary folder (`/tmp`) is shared by every user.
- It opens no network connection and sends no telemetry.
  `test/architecture_test.dart` fails if code that does is added.
- The command line prints the names you pass it and what the headers say,
  nothing else. Control characters, a leading `::` and any `##[` are escaped,
  so a file name cannot drive the terminal or a GitHub Actions log.

## What to expect

You will usually get a first reply within a week. Once the issue is
confirmed, a fix is prepared in the private advisory, released, and the
advisory is published with credit to you unless you prefer otherwise.
