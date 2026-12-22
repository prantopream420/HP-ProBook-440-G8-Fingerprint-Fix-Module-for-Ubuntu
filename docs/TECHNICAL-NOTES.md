# Technical notes

## Device and firmware

| Item | Value |
|---|---|
| USB vendor/product | `04f3:0c5e` |
| Driver | `elanmoc` |
| Sensor family | ELAN ARM-M4 MOC |
| Tested firmware | 3014; 0302 (see "Firmware 0302" below) |
| Bulk OUT endpoint | `0x01` |
| Ordinary command IN endpoint | `0x83` |
| Cancellable MOC IN endpoint | `0x84` |

## Confirmed legacy protocol behavior

| Purpose | Command | Response | Endpoint |
|---|---|---|---|
| Get enrolled count | `40 ff 04` | 2 bytes | `0x83` |
| Identify | `40 ff 03` | 2 bytes; byte 1 is matched slot or error | `0x84` |
| Read slot information | `40 ff 12 <slot>` | up to 64 bytes | `0x83` |
| Erase all templates | `40 ff 99` | no response expected | OUT `0x01` |

The modern re-enrollment command `40 ff 22` is not supported by firmware 3014
and is skipped. Treating legacy abort `40 ff 02` as a two-byte-response command
caused a timeout on this device, so the final implementation does not wait for
that response. A standalone arbitrary per-slot delete with `40 ff 13` was not
proven reliable and is intentionally not advertised by this project.

## Reset stabilization

After `g_usb_device_reset`, firmware 3014 needs time before ordinary command
traffic is reliable. Without a delay, slot-information requests could collapse
to the short response `40 ff`. The device-open path now waits 1500 ms
asynchronously before claiming and initializing the interface.

## Record parsing

Firmware 3014 slot information stores the user-ID length at byte 6 and the ID
starting at byte 7. Linux-owned records use an ID beginning with `FP`, such as
the libfprint convention:

```text
FP1-<date>-<finger-code>-<random-id>-<username>
```

Binary or non-`FP` records may belong to Windows or another implementation.
They are listed internally as foreign and never accepted as a Linux match.

## Identify state-machine correction

The sensor first returns a matched slot from `40 ff 03`. The driver then starts
an asynchronous `40 ff 12 <slot>` request to recover the identity. Completing
the identify state machine before that callback returned caused crashes and
lost match results. The patched callback completes the operation only after the
slot record is parsed and compared with the requested `FpPrint`.

## Firmware 0302

Some `04f3:0c5e` units (seen on an HP ProBook 450 G8) report firmware `03 02`
from `40 19`. Enrollment works as on 3014, but identify behaves differently:

| Behavior | Firmware 0302 |
|---|---|
| Identify after `40 ff 14 03` | always `40 fd` (no match), even for a finger enrolled seconds earlier |
| Identify after `40 ff 14 00` | `40 <slot>` for a match, `40 fd` otherwise |
| Mode-00 state | survives USB resets and later mode-03 commands until template storage is cleared (`40 ff 98`) |
| `40 ff 12 <slot>` | 71-byte reply `40 00 00 00 00 00 <len> <user-id>` right after a match; `40 ff` otherwise |
| Delete `40 ff 13` | needs the commit identity layout (user data at byte 5); with byte 3 the reply is `40 ff` |

The driver therefore sends mode `00` before identify only when the firmware
reports `0x0302`; firmware 3014 keeps mode `03`. The matched-identity read uses
71 bytes and delete uses the commit layout for `04f3:0c5e`. Because the mode-00
state persists, a test only proves the fix if the USB log shows `40 ff 14 00`
being sent.

Validated on firmware 0302 under fprintd: 20/20 `verify-match` (two fingers),
a wrong finger rejected, enroll and per-finger delete (sensor count 3 → 2), and
GNOME lock-screen unlock. Listing sensor records still fails unless a match just
happened (fprintd only logs "Failed to query prints").

## Build configuration used by the recovery file

```bash
meson setup build source \
  --buildtype=release \
  --prefix=/usr/local \
  --libdir=lib/x86_64-linux-gnu \
  -Ddoc=false \
  -Ddrivers=elanmoc \
  -Dgtk-examples=false \
  -Dinstalled-tests=false \
  -Dintrospection=false \
  -Dtod=true \
  -Dudev_hwdb=disabled \
  -Dudev_rules=disabled
meson compile -C build
```

Ubuntu's TOD fork requires `-Dtod=true` even though only the core
`libfprint-2.so.2.0.0` is installed by the recovery file.

## Installation strategy

The patched core library is installed at:

```text
/usr/local/lib/<multiarch>/libfprint-2.so.2.0.0
```

`ldconfig` gives `/usr/local` precedence while leaving Ubuntu's packaged copy
under `/usr/lib/<multiarch>/` untouched. This makes rollback straightforward.

A previous `/usr/local` library is backed up to `/var/backups/elan-0c5e-repair/`,
not next to the library: `ldconfig` would treat a `libfprint-2.so.2.0.0.<suffix>`
file in the library directory as a newer version and link `libfprint-2.so.2` to it.

## Validation completed

- Full source diff passed `git diff --check`.
- The embedded archive passed its internal SHA-256 check.
- A clean extraction configured and compiled successfully.
- A staged Meson installation produced `libfprint-2.so.2.0.0` at the path the
  installer expects.
- `fprintd` loaded the `/usr/local` library and detected one sensor.
- Clean enrollment completed in nine stages.
- Two normal-mode verification runs returned `verify-match`.
- The standard Ubuntu `fprintd` PAM profile was enabled.

## Recovery-file format

`ELAN-0C5E-Ubuntu-Repair.run` is a Bash installer header followed by a gzip
compressed tar archive of the tracked patched source. The header stores and
checks the payload SHA-256 before extraction. The repository-level
`SHA256SUMS` protects the complete combined file.
