#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 RECOVERY.run OUTPUT_DIRECTORY" >&2
  exit 2
fi

recovery_file="$(readlink -f "$1")"
output_directory="$2"
marker="__ELAN_0C5E_SOURCE_ARCHIVE_BELOW__"

[[ -f "$recovery_file" ]] || {
  echo "Recovery file not found: $recovery_file" >&2
  exit 1
}

[[ ! -e "$output_directory" ]] || {
  echo "Output path already exists: $output_directory" >&2
  exit 1
}

payload_line="$(awk -v marker="$marker" '$0 == marker { print NR + 1; exit }' "$recovery_file")"
[[ -n "$payload_line" ]] || {
  echo "Embedded archive marker not found." >&2
  exit 1
}

expected_hash="$(sed -n 's/^EXPECTED_PAYLOAD_SHA256="\([0-9a-f]\{64\}\)"/\1/p' "$recovery_file" | head -n 1)"
archive="$(mktemp -t elan-0c5e-source.XXXXXX.tar.gz)"
trap 'rm -f -- "$archive"' EXIT

tail -n +"$payload_line" "$recovery_file" > "$archive"
actual_hash="$(sha256sum "$archive" | awk '{print $1}')"
[[ "$actual_hash" == "$expected_hash" ]] || {
  echo "Embedded archive checksum mismatch." >&2
  exit 1
}

mkdir -p "$output_directory"
tar -xzf "$archive" -C "$output_directory"
echo "Extracted verified source to: $output_directory"
