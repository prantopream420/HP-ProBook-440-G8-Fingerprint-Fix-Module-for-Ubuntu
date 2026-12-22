# HP ProBook 440 G8 Fingerprint Fix Module for Ubuntu

An experimentally validated `libfprint` patch and self-contained recovery
installer for the ELAN ARM-M4 fingerprint sensor with USB ID `04f3:0c5e`.

The fix was developed and tested on:

- HP ProBook 440 G8
- ELAN `04f3:0c5e`, firmware 3014
- ELAN `04f3:0c5e`, firmware 0302 (HP ProBook 450 G8; see docs/TECHNICAL-NOTES.md)
- Ubuntu 26.04, x86_64
- `libfprint` 1.95.1+tod1
- `fprintd` 1.94.5

> [!WARNING]
> This is a hardware- and firmware-specific community fix, not an upstream
> Ubuntu or libfprint release. Read the template-erasure warning before using
> the installer.

## What this fixes

The sensor uses an older ARM-M4 command family that differs from the modern
ELAN MOC path in Ubuntu's `elanmoc` driver. The stock path could probe the
device but could not reliably list, identify, and map its stored templates to
Ubuntu users.

This project adds the device-specific behavior needed to:

- register USB device `04f3:0c5e`;
- wait for firmware recovery after a USB reset;
- identify with legacy command `40 ff 03`;
- read a matched slot with `40 ff 12 <slot>`;
- parse firmware-3014 user records;
- keep the asynchronous identify state machine alive until slot metadata is
  received;
- reject foreign/Windows records instead of authenticating the wrong identity;
- skip a modern re-enrollment command unsupported by this firmware; and
- support a deliberate erase-all recovery command when old templates conflict.

The complete source-level changes are reviewable in
[`patches/elanmoc-04f3-0c5e.patch`](patches/elanmoc-04f3-0c5e.patch).

## Quick recovery after reinstalling Ubuntu

Download [`ELAN-0C5E-Ubuntu-Repair.run`](ELAN-0C5E-Ubuntu-Repair.run), open a
terminal in its directory, and run:

```bash
sha256sum -c SHA256SUMS
chmod +x ELAN-0C5E-Ubuntu-Repair.run
./ELAN-0C5E-Ubuntu-Repair.run
```

Run it as your normal desktop user, **not** with `sudo`. The installer requests
Ubuntu authorization only for the steps that require it.

The recovery file:

1. verifies its embedded patched source archive;
2. installs build and fingerprint dependencies from Ubuntu;
3. builds a minimal ELAN-enabled `libfprint`;
4. installs the core library under `/usr/local` without overwriting Ubuntu's
   packaged library;
5. enables the standard `fprintd` PAM profile;
6. optionally clears conflicting sensor templates; and
7. enrolls and verifies the right index finger.

An internet connection is required for Ubuntu packages.

### Important template-erasure warning

If the installer asks whether to clear existing templates, pressing Enter keeps
them. Typing `ERASE` sends `40 ff 99` to the sensor and removes **every
fingerprint template stored inside the sensor**, including templates enrolled
by Windows. It does not erase files or passwords.

Use `ERASE` only when you intend to re-enroll fingerprints in the operating
systems that need them.

## Verify an installation

```bash
fprintd-list "$USER"
fprintd-verify -f right-index-finger "$USER"
```

A successful test ends with:

```text
Verify result: verify-match (done)
```

`fprintd` is socket/D-Bus activated and may show as inactive when idle. That is
normal; `fprintd-list` or a login request starts it again.

## Repository layout

- `ELAN-0C5E-Ubuntu-Repair.run` — one-file recovery installer with embedded
  patched source;
- `SHA256SUMS` — checksum for the recovery file;
- `installer/` — human-reviewable installer header;
- `patches/` — complete driver diff against the Ubuntu 1.95.1+tod1 baseline;
- `scripts/` — extraction and reproduction helpers;
- `docs/TECHNICAL-NOTES.md` — protocol findings and implementation details;
- `docs/TROUBLESHOOTING.md` — diagnostics and rollback instructions.

## Scope and compatibility

The supplied recovery file is tested on Ubuntu 26.04 x86_64. It warns before
building on a different Ubuntu release. A future `fprintd` or `libfprint` ABI
may require rebasing the patch instead of installing this saved version.

This project deliberately builds only the `elanmoc` driver. Do not use it for a
different fingerprint sensor.

## Privacy

The repository contains no fingerprint images, biometric templates, Linux
account records, passwords, access tokens, or private diagnostic logs. The
recovery file generates a local timestamped log when the user runs it.

## License

This work is distributed under the GNU Lesser General Public License v2.1 or
later to remain compatible with libfprint. The embedded source retains the
original libfprint copyright and licensing information. See [`LICENSE`](LICENSE)
and [`NOTICE`](NOTICE).
