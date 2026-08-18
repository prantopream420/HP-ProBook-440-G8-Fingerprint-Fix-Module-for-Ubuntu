# Security and privacy

## Biometric data

This repository must never contain fingerprint images, biometric templates, or
files copied from `/var/lib/fprint`. Diagnostic logs should be reviewed before
sharing because user IDs and device state can appear in debug output.

The published recovery file and patch were scanned for the local password,
Linux home path, enrolled-print identifiers, GitHub tokens, and common API-key
patterns before release.

## Privileged operations

Run the recovery file as a normal desktop user. It uses `sudo` for package
installation, the `/usr/local` library installation, PAM configuration, and the
optional sensor-template wipe. Never modify the installer to embed a password.

## Destructive operation

Typing `ERASE` at the installer's warning sends the firmware erase-all command
and deletes all templates inside the fingerprint sensor, including Windows
templates. The default action is to keep existing templates.

## Reporting a problem

Open a GitHub issue with the Ubuntu release, laptop model, USB ID, firmware
version, and a redacted log excerpt. Do not post passwords, authentication
tokens, `/var/lib/fprint` contents, or unredacted personal identifiers.
