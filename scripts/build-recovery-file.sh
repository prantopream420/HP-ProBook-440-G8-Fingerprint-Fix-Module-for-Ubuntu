#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 PATCHED_LIBFPRINT_GIT_DIRECTORY [OUTPUT.run]" >&2
  exit 2
fi

source_directory="$(readlink -f "$1")"
repository_root="$(cd "$(dirname "$0")/.." && pwd)"
header="$repository_root/installer/ELAN-0C5E-Ubuntu-Repair.header.sh"
output="${2:-$repository_root/ELAN-0C5E-Ubuntu-Repair.run}"

[[ -d "$source_directory/.git" ]] || {
  echo "The source directory must be a Git worktree." >&2
  exit 1
}
[[ -f "$header" ]] || {
  echo "Installer header not found: $header" >&2
  exit 1
}

temporary_directory="$(mktemp -d -t elan-0c5e-package.XXXXXX)"
trap 'rm -rf -- "$temporary_directory"' EXIT
archive="$temporary_directory/libfprint-source.tar.gz"
generated_header="$temporary_directory/installer-header.sh"

git -C "$source_directory" ls-files -z |
  tar -C "$source_directory" --null -T - -czf "$archive"
payload_hash="$(sha256sum "$archive" | awk '{print $1}')"

sed -E \
  "s/^EXPECTED_PAYLOAD_SHA256=\"[0-9a-f_]+\"/EXPECTED_PAYLOAD_SHA256=\"$payload_hash\"/" \
  "$header" > "$generated_header"

cp "$generated_header" "$output"
dd if="$archive" of="$output" oflag=append conv=notrunc status=none
chmod 0755 "$output"
"$output" --check
sha256sum "$output"
