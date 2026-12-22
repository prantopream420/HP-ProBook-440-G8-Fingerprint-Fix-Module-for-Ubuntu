# Changelog

## Unreleased

- Added firmware 0302 support: send mode `00` before identify when the sensor
  reports firmware `0x0302` (firmware 3014 keeps mode `03`).
- Read the matched-identity reply as 71 bytes instead of 64.
- Fixed per-finger delete: send the identity in the same layout as commit.
- Installer: keep library backups in `/var/backups/elan-0c5e-repair/` so
  `ldconfig` cannot link `libfprint-2.so.2` to a backup.
- The recovery file `ELAN-0C5E-Ubuntu-Repair.run` and `SHA256SUMS` still need
  to be regenerated with `scripts/build-recovery-file.sh`.

## 1.0.0 — 2026-08-18

- Added ELAN `04f3:0c5e` device recognition.
- Added firmware-3014 reset stabilization.
- Added legacy identify and finger-information commands.
- Added parsing and mapping for libfprint-owned sensor records.
- Added safe handling of foreign/Windows records.
- Fixed asynchronous identify completion ordering.
- Skipped unsupported re-enrollment behavior on this firmware.
- Added an explicit erase-all recovery path for conflicting templates.
- Added a self-contained Ubuntu recovery installer with embedded source.
- Validated clean build, staged installation, enrollment, and two successful
  normal-mode `verify-match` results.
