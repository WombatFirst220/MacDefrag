# Changelog

All notable changes to MacDefrag are listed here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
version numbers follow [Semantic Versioning](https://semver.org/) (`MAJOR.MINOR.PATCH`).

New entries go under **Unreleased**. `scripts/bump-version.sh` turns that
section into the next version when a release is prepared.

## [Unreleased]

### Added

- BIOS boot screen: when the screen saver starts with the MS-DOS, Windows 9x or OS/2 theme, a short made-up PC power-on screen with memory test and drive detection plays first; with sounds on it ends with a speaker beep. New option **Show boot screen** (on by default).
- `scripts/preview.sh` also renders the boot screen and checks when it appears.

## [0.5.0] - 2026-12-03

### Added

- Five switchable themes — MS-DOS (DEFRAG), Windows 9x, Classic Mac OS, OS/2 Warp and BeOS — plus a Random option that picks a new theme every cycle.
- Optional hard-disk sounds (platter hum, seek ticks and arm-sweep chirps) with a volume control in the settings sheet.
- Source code and Xcode project in the repository.
- Release build signed with a Developer ID certificate and notarized by Apple (`scripts/notarize.sh`), so macOS installs it without warnings, also offline.
- `scripts/preview.sh` smoke test: Gatekeeper check and a snapshot of every theme and of the settings sheet.
- Version number shown in the settings sheet.
- `CHANGELOG.md` and `scripts/bump-version.sh`, which sets the version, increases the build number and dates the changelog in one step.
- `scripts/notarize.sh` refuses to build a version without a changelog entry and prints the release notes at the end.

### Changed

- New bundle identifier `de.johannesehrlich.MacDefrag`. Settings from older builds have to be chosen once again.
- README merged and updated (requirements: macOS 26 Tahoe, Xcode 26), with a step-by-step installation guide and a troubleshooting section.
- Version numbers have three parts (`0.5.0` instead of `0.5`); release tags are named `v0.5.0`.
