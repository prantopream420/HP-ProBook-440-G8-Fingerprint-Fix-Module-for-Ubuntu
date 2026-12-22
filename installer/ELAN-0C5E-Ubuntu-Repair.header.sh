#!/usr/bin/env bash
set -Eeuo pipefail

EXPECTED_PAYLOAD_SHA256="e120eeec31746191d3223e684e763b9b6b52deb502558c0f4de438e266d41363"
PAYLOAD_MARKER="__ELAN_0C5E_SOURCE_ARCHIVE_BELOW__"
SELF_PATH="$(readlink -f "$0")"
TEMP_ROOT=""

cleanup()
{
  if [[ -n "$TEMP_ROOT" && -d "$TEMP_ROOT" ]]; then
    rm -rf -- "$TEMP_ROOT"
  fi
}
trap cleanup EXIT

fail()
{
  echo
  echo "ERROR: $*" >&2
  exit 1
}

payload_line()
{
  awk -v marker="$PAYLOAD_MARKER" '$0 == marker { print NR + 1; exit }' "$SELF_PATH"
}

extract_and_verify_payload()
{
  local first_line archive actual_hash

  first_line="$(payload_line)"
  [[ -n "$first_line" ]] || fail "The embedded source archive marker is missing."

  TEMP_ROOT="$(mktemp -d -t elan-0c5e-repair.XXXXXX)"
  archive="$TEMP_ROOT/libfprint-source.tar.gz"
  mkdir -p "$TEMP_ROOT/source"
  tail -n +"$first_line" "$SELF_PATH" > "$archive"

  actual_hash="$(sha256sum "$archive" | awk '{print $1}')"
  [[ "$actual_hash" == "$EXPECTED_PAYLOAD_SHA256" ]] ||
    fail "The embedded driver archive is damaged (checksum mismatch)."

  tar -xzf "$archive" -C "$TEMP_ROOT/source"
  [[ -f "$TEMP_ROOT/source/meson.build" ]] ||
    fail "The embedded driver source could not be extracted."
  grep -q '0x0c5e' "$TEMP_ROOT/source/libfprint/drivers/elanmoc/elanmoc.c" ||
    fail "The embedded source does not contain the ELAN 04f3:0c5e fix."
}

if [[ "${1:-}" == "--check" ]]; then
  extract_and_verify_payload
  echo "ELAN 04f3:0c5e recovery file: integrity check passed."
  echo "Embedded source version: $(sed -n "s/^[[:space:]]*version: '\([^']*\)'.*/\1/p" "$TEMP_ROOT/source/meson.build" | head -n 1)"
  exit 0
fi

if [[ "${1:-}" == "--help" ]]; then
  echo "Usage: $0 [--check]"
  echo
  echo "Run without sudo. The installer requests Ubuntu authorization when needed."
  echo "--check verifies the embedded source without changing the computer."
  exit 0
fi

[[ $EUID -ne 0 ]] || fail "Run this file as your normal Ubuntu user, without sudo."
[[ "$(uname -m)" == "x86_64" ]] || fail "This recovery file supports x86_64 Ubuntu only."
command -v sudo >/dev/null || fail "sudo is required."

if [[ -r /etc/os-release ]]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  [[ "${ID:-}" == "ubuntu" ]] || fail "This recovery file is intended for Ubuntu."
  if [[ "${VERSION_ID:-}" != "26.04" ]]; then
    echo "WARNING: This file was tested on Ubuntu 26.04; this system reports ${VERSION_ID:-unknown}."
    read -r -p "Type CONTINUE to build it on this Ubuntu release: " release_answer
    [[ "$release_answer" == "CONTINUE" ]] || exit 1
  fi
fi

extract_and_verify_payload

LOG_FILE="$HOME/ELAN-0C5E-repair-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "ELAN 04f3:0c5e Ubuntu fingerprint recovery"
echo "Log: $LOG_FILE"
echo
echo "This will build and install the saved driver fix, enable Ubuntu fingerprint"
echo "authentication, and offer to enroll a new right-index fingerprint."
read -r -p "Continue? [Y/n] " continue_answer
[[ "${continue_answer:-Y}" =~ ^[Yy]$ ]] || exit 0

sudo -v

echo
echo "[1/6] Installing Ubuntu build and fingerprint packages..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  build-essential \
  fprintd \
  libglib2.0-dev \
  libgudev-1.0-dev \
  libgusb-dev \
  libpam-fprintd \
  libssl-dev \
  libusb-1.0-0-dev \
  meson \
  ninja-build \
  pkg-config \
  usbutils

lsusb | grep -qi '04f3:0c5e' ||
  fail "The ELAN 04f3:0c5e fingerprint sensor is not visible over USB."

echo
echo "[2/6] Building the patched libfprint driver..."
MULTIARCH="$(gcc -print-multiarch)"
BUILD_DIR="$TEMP_ROOT/build"
STAGE_DIR="$TEMP_ROOT/stage"

meson setup "$BUILD_DIR" "$TEMP_ROOT/source" \
  --buildtype=release \
  --prefix=/usr/local \
  --libdir="lib/$MULTIARCH" \
  -Ddoc=false \
  -Ddrivers=elanmoc \
  -Dgtk-examples=false \
  -Dinstalled-tests=false \
  -Dintrospection=false \
  -Dtod=true \
  -Dudev_hwdb=disabled \
  -Dudev_rules=disabled
meson compile -C "$BUILD_DIR"
DESTDIR="$STAGE_DIR" meson install -C "$BUILD_DIR"

BUILT_LIBRARY="$(find "$STAGE_DIR/usr/local/lib/$MULTIARCH" -maxdepth 1 \
  -type f -name 'libfprint-2.so.2.*' -print -quit)"
[[ -n "$BUILT_LIBRARY" ]] || fail "The patched core library was not produced."

echo
echo "[3/6] Installing the patched library..."
sudo systemctl stop fprintd 2>/dev/null || true
sudo install -d -m 0755 "/usr/local/lib/$MULTIARCH"
# Keep backups outside the library directory: ldconfig treats a
# "libfprint-2.so.2.0.0.<suffix>" file there as a newer version and would
# point libfprint-2.so.2 at the backup instead of the new library.
BACKUP_DIR="/var/backups/elan-0c5e-repair"
sudo install -d -m 0755 "$BACKUP_DIR"
for stray in "/usr/local/lib/$MULTIARCH"/libfprint-2.so.2.0.0.pre-0c5e-repair-*; do
  if [[ -e "$stray" ]]; then
    sudo mv "$stray" "$BACKUP_DIR/"
  fi
done
if [[ -f "/usr/local/lib/$MULTIARCH/libfprint-2.so.2.0.0" ]]; then
  sudo cp -a "/usr/local/lib/$MULTIARCH/libfprint-2.so.2.0.0" \
    "$BACKUP_DIR/libfprint-2.so.2.0.0.pre-0c5e-repair-$(date +%Y%m%d-%H%M%S)"
fi
sudo install -m 0755 "$BUILT_LIBRARY" \
  "/usr/local/lib/$MULTIARCH/libfprint-2.so.2.0.0"
sudo ln -sfn libfprint-2.so.2.0.0 "/usr/local/lib/$MULTIARCH/libfprint-2.so.2"
sudo ldconfig
sudo systemctl start fprintd

ldd /usr/libexec/fprintd | grep -F "/usr/local/lib/$MULTIARCH/libfprint-2.so.2" >/dev/null ||
  fail "fprintd did not load the locally installed patched library."

echo
echo "[4/6] Enabling Ubuntu fingerprint authentication..."
sudo pam-auth-update --enable fprintd

echo
echo "If Windows or an older Ubuntu installation stored fingerprints in the sensor,"
echo "they can conflict with the new Ubuntu identity. Erasing affects fingerprint"
echo "templates only; it does not erase files or passwords."
read -r -p "Type ERASE to clear every existing sensor fingerprint, or press Enter to keep them: " erase_answer

if [[ "$erase_answer" == "ERASE" ]]; then
  echo
  echo "[5/6] Erasing existing sensor fingerprint templates..."
  cat > "$TEMP_ROOT/wipe-elan-0c5e.c" <<'WIPE_SOURCE'
#include <libusb.h>
#include <stdio.h>

int main (void)
{
  libusb_context *context = NULL;
  libusb_device_handle *device = NULL;
  unsigned char command[] = { 0x40, 0xff, 0x99 };
  int transferred = 0;
  int result = libusb_init (&context);

  if (result != LIBUSB_SUCCESS)
    return 1;
  device = libusb_open_device_with_vid_pid (context, 0x04f3, 0x0c5e);
  if (device == NULL)
    {
      libusb_exit (context);
      return 1;
    }
  libusb_set_auto_detach_kernel_driver (device, 1);
  result = libusb_claim_interface (device, 0);
  if (result == LIBUSB_SUCCESS)
    result = libusb_bulk_transfer (device, 0x01, command, sizeof command,
                                   &transferred, 2000);
  if (result == LIBUSB_SUCCESS)
    libusb_release_interface (device, 0);
  libusb_close (device);
  libusb_exit (context);
  if (result != LIBUSB_SUCCESS || transferred != (int) sizeof command)
    {
      fprintf (stderr, "The sensor did not accept the erase command.\n");
      return 1;
    }
  puts ("The sensor accepted the erase-all command.");
  return 0;
}
WIPE_SOURCE

  gcc -Wall -Wextra -O2 -I/usr/include/libusb-1.0 \
    "$TEMP_ROOT/wipe-elan-0c5e.c" -lusb-1.0 -o "$TEMP_ROOT/wipe-elan-0c5e"
  sudo systemctl stop fprintd 2>/dev/null || true
  sudo "$TEMP_ROOT/wipe-elan-0c5e"

  if [[ -d "/var/lib/fprint/$USER/elanmoc" ]]; then
    sudo mv "/var/lib/fprint/$USER/elanmoc" \
      "/var/lib/fprint/$USER/elanmoc.pre-0c5e-wipe-$(date +%Y%m%d-%H%M%S)"
  fi
  sudo systemctl start fprintd
else
  echo "[5/6] Existing sensor templates were kept."
fi

echo
echo "[6/6] Enrolling and verifying the right index finger..."
echo "Lift and retouch the same right index finger after every accepted scan."
fprintd-enroll -f right-index-finger "$USER"
echo
echo "Touch the right index finger once more for verification."
fprintd-verify -f right-index-finger "$USER"

echo
echo "Installed library:"
ldd /usr/libexec/fprintd | grep 'libfprint-2\.so'
echo
fprintd-list "$USER"
echo
echo "Recovery completed. The fingerprint should now work for Ubuntu unlocking."
echo "Keep this recovery file and the log shown at the top."
exit 0

__ELAN_0C5E_SOURCE_ARCHIVE_BELOW__
