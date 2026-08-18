# Contributing

Contributions should remain narrowly scoped to ELAN `04f3:0c5e` unless a change
is clearly safe for other `elanmoc` devices.

## Development baseline

- Ubuntu source version: `libfprint` 1.95.1+tod1
- Local baseline commit: `175cd00` (`Baseline Ubuntu libfprint 1.95.1+tod1`)
- Tested device: ELAN `04f3:0c5e`, firmware 3014

Apply `patches/elanmoc-04f3-0c5e.patch` to the matching baseline, or extract the
exact patched source from the recovery file with:

```bash
scripts/extract-embedded-source.sh ELAN-0C5E-Ubuntu-Repair.run extracted-source
```

## Required checks

Before proposing a change:

1. run `git diff --check`;
2. build with the options documented in `docs/TECHNICAL-NOTES.md`;
3. run the recovery file's `--check` mode;
4. confirm `fprintd-list` does not expose foreign records as Linux identities;
5. test match and no-match paths on real hardware; and
6. redact all logs before attaching them.

Do not commit build directories, fingerprint storage files, USB captures that
contain personal records, passwords, or authentication tokens.
