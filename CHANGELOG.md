# Changelog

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
