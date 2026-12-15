#!/usr/bin/env bash
# Boot the Aurora OS ISO in QEMU for a quick test, without VMware.
#
#   ./test-in-qemu.sh                    UEFI, boot the newest ISO in out/, 40 GB test disk
#   ./test-in-qemu.sh path/to/file.iso   a specific ISO
#   ./test-in-qemu.sh --bios             legacy BIOS instead of UEFI
#   ./test-in-qemu.sh --disk             boot the installed test disk (no ISO)
#   ./test-in-qemu.sh --vmware           emulate VMware's SVGA adapter (exercises vmwgfx)
#   ./test-in-qemu.sh --reset            delete the test disk and UEFI variables first
#
# Env: RAM (MB, default 4096), CPUS (default 4), DISK_SIZE (default 40G)
#
# Needs: qemu-system-x86_64, qemu-img, and for UEFI the OVMF firmware
#   Debian/Ubuntu: sudo apt install qemu-system-x86 qemu-utils ovmf
#   Fedora:        sudo dnf install qemu-kvm edk2-ovmf
#   macOS:         brew install qemu
set -euo pipefail
cd "$(dirname "$0")"

RAM="${RAM:-4096}"
CPUS="${CPUS:-4}"
DISK_SIZE="${DISK_SIZE:-40G}"
STATE=out/qemu
DISK="$STATE/aurora-test-disk.qcow2"
FIRMWARE=uefi
BOOT=cdrom
VGA=(-device virtio-vga)
ISO=""

for arg in "$@"; do
  case "$arg" in
    --bios)   FIRMWARE=bios ;;
    --disk)   BOOT=disk ;;
    --vmware) VGA=(-vga vmware) ;;
    --reset)  rm -rf "$STATE" ;;
    -h|--help) sed -n '2,19p' "$0"; exit 0 ;;
    -*) echo "E: unknown option $arg" >&2; exit 1 ;;
    *)  ISO="$arg" ;;
  esac
done

command -v qemu-system-x86_64 >/dev/null || { echo "E: qemu-system-x86_64 not found (see --help)" >&2; exit 1; }
command -v qemu-img >/dev/null || { echo "E: qemu-img not found (see --help)" >&2; exit 1; }

if [ "$BOOT" = cdrom ]; then
  if [ -z "$ISO" ]; then
    ISO="$(ls -t out/*.iso 2>/dev/null | head -n1 || true)"
  fi
  [ -n "$ISO" ] && [ -f "$ISO" ] || { echo "E: no ISO found; build one with ./build.sh or pass a path" >&2; exit 1; }
fi

mkdir -p "$STATE"
[ -f "$DISK" ] || qemu-img create -q -f qcow2 "$DISK" "$DISK_SIZE"

# Acceleration: KVM on Linux, HVF on Intel macOS, otherwise slow emulation
accel=tcg; cpu=max
if [ -w /dev/kvm ]; then
  accel=kvm; cpu=host
elif [ "$(uname -s)" = Darwin ] && [ "$(uname -m)" = x86_64 ]; then
  accel=hvf; cpu=host
else
  echo "W: no hardware acceleration available; the VM will be slow." >&2
fi

fw=()
if [ "$FIRMWARE" = uefi ]; then
  code=""; vars=""
  for c in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd \
           /usr/share/edk2/ovmf/OVMF_CODE.fd /usr/share/edk2/x64/OVMF_CODE.4m.fd \
           /usr/share/qemu/edk2-x86_64-code.fd \
           /opt/homebrew/share/qemu/edk2-x86_64-code.fd /usr/local/share/qemu/edk2-x86_64-code.fd; do
    [ -f "$c" ] && { code="$c"; break; }
  done
  [ -n "$code" ] || { echo "E: OVMF UEFI firmware not found (install ovmf / edk2-ovmf, or use --bios)" >&2; exit 1; }
  for v in "${code/CODE/VARS}" /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd \
           /usr/share/edk2/ovmf/OVMF_VARS.fd /usr/share/edk2/x64/OVMF_VARS.4m.fd \
           "$(dirname "$code")/edk2-i386-vars.fd"; do
    [ -f "$v" ] && { vars="$v"; break; }
  done
  [ -n "$vars" ] || { echo "E: OVMF VARS template not found next to $code" >&2; exit 1; }
  [ -f "$STATE/OVMF_VARS.fd" ] || cp "$vars" "$STATE/OVMF_VARS.fd"
  fw=(-drive "if=pflash,format=raw,readonly=on,file=$code"
      -drive "if=pflash,format=raw,file=$STATE/OVMF_VARS.fd")
fi

media=(-drive "file=$DISK,if=virtio,format=qcow2")
if [ "$BOOT" = cdrom ]; then
  # shellcheck disable=SC2054  # commas are QEMU option syntax
  media+=(-drive "file=$ISO,media=cdrom,readonly=on" -boot order=dc,menu=on)
else
  media+=(-boot order=c)
fi

echo "Starting QEMU: firmware=$FIRMWARE accel=$accel boot=$BOOT ram=${RAM}MB cpus=$CPUS"
[ "$BOOT" = cdrom ] && echo "ISO: $ISO"
exec qemu-system-x86_64 \
  -name "Aurora OS test" \
  -machine q35,accel="$accel" -cpu "$cpu" -smp "$CPUS" -m "$RAM" \
  ${fw[@]+"${fw[@]}"} \
  "${VGA[@]}" -display default \
  -device qemu-xhci -device usb-tablet \
  -nic user,model=virtio-net-pci \
  -audiodev none,id=noaudio -device intel-hda -device hda-duplex,audiodev=noaudio \
  -rtc base=localtime \
  "${media[@]}"
