# Troubleshooting and rollback

## Check the recovery file without changing the system

```bash
./ELAN-0C5E-Ubuntu-Repair.run --check
```

Expected output:

```text
ELAN 04f3:0c5e recovery file: integrity check passed.
Embedded source version: 1.95.1+tod1
```

## Sensor is not visible

```bash
lsusb | grep -i '04f3:0c5e'
```

If nothing is returned, confirm the laptop model, firmware settings, and that
the internal USB sensor has not been disabled in BIOS/UEFI.

## Inspect enrolled fingers

```bash
fprintd-list "$USER"
```

## Test a fingerprint

```bash
fprintd-verify -f right-index-finger "$USER"
```

## Old Windows templates cause the wrong match

A firmware-3014 sensor can retain templates across operating-system changes.
If identification repeatedly maps to a foreign record, rerun the recovery file
and type `ERASE` at the explicit template warning. This deletes every template
inside the sensor, including Windows templates, so re-enrollment is required.

## `fprintd` appears inactive

This service normally exits when idle and is started again through D-Bus.
Trigger it with:

```bash
fprintd-list "$USER"
systemctl is-active fprintd
```

## Confirm which library fprintd loads

```bash
ldd /usr/libexec/fprintd | grep 'libfprint-2.so'
```

The repaired installation should resolve to `/usr/local/lib/...`.

## View service logs

```bash
journalctl -u fprintd --since '10 minutes ago' --no-pager
```

Redact usernames, record IDs, and other personal information before sharing a
log publicly.

## Disable fingerprint authentication only

```bash
sudo pam-auth-update --disable fprintd
```

## Roll back the locally installed library

Replace `<multiarch>` with the result of `gcc -print-multiarch` (normally
`x86_64-linux-gnu`):

```bash
sudo systemctl stop fprintd
sudo rm /usr/local/lib/<multiarch>/libfprint-2.so.2
sudo rm /usr/local/lib/<multiarch>/libfprint-2.so.2.0.0
sudo ldconfig
sudo systemctl start fprintd
```

Ubuntu's packaged library remains under `/usr/lib/<multiarch>/` and was not
overwritten.
