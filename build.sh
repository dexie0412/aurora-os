#!/usr/bin/env bash
# Build the Aurora OS live/installer ISO with Debian live-build.
#
#   sudo ./build.sh                 build (reuses the package cache)
#   sudo ./build.sh --clean         wipe all caches first (full rebuild)
#   sudo WITH_CHROMIUM=1 ./build.sh also install Chromium
#   sudo WITH_WINE=1 ./build.sh     also install Wine
#
# Environment:
#   AURORA_MIRROR           Debian mirror   (default http://deb.debian.org/debian/)
#   AURORA_SECURITY_MIRROR  security mirror (default http://security.debian.org/debian-security/)
#   AURORA_VERSION          version string  (default 1.0)
#   SKIP_PACKAGE_CHECK=1    skip the package-name check against the mirror
#
# Must run as root on an amd64 Debian/Ubuntu host with live-build, or use
# ./build-in-docker.sh from any OS with Docker.
set -Eeuo pipefail

cd "$(dirname "$(readlink -f "$0")")"
PROJECT_DIR="$PWD"
OUT_DIR="$PROJECT_DIR/out"
LOG="$PROJECT_DIR/build.log"
export AURORA_VERSION="${AURORA_VERSION:-1.0}"
export AURORA_MIRROR="${AURORA_MIRROR:-http://deb.debian.org/debian/}"
export AURORA_SECURITY_MIRROR="${AURORA_SECURITY_MIRROR:-http://security.debian.org/debian-security/}"
START_TS=$(date +%s)

c_red=$'\e[1;31m'; c_grn=$'\e[1;32m'; c_ylw=$'\e[1;33m'; c_blu=$'\e[1;34m'; c_off=$'\e[0m'
[ -t 1 ] || { c_red=; c_grn=; c_ylw=; c_blu=; c_off=; }
step() { printf '\n%s==> %s%s\n' "$c_blu" "$*" "$c_off"; }
warn() { printf '%sW: %s%s\n' "$c_ylw" "$*" "$c_off" >&2; }
die()  { printf '%sE: %s%s\n' "$c_red" "$*" "$c_off" >&2; exit 1; }

on_error() {
  local rc=$? line=$1
  printf '\n%sBuild failed (exit %s, build.sh line %s).%s\n' "$c_red" "$rc" "$line" "$c_off" >&2
  if [ -f "$LOG" ]; then
    printf 'Last 40 lines of %s:\n' "$LOG" >&2
    tail -n 40 "$LOG" >&2 || true
    if grep -qE 'E: (Unable to locate package|Package .* has no installation candidate)' "$LOG"; then
      printf '\n%sHint:%s a package name is not available in trixie. Fix the list in config/package-lists/.\n' "$c_ylw" "$c_off" >&2
    fi
    if grep -qE 'could not download|Could not resolve|Temporary failure resolving' "$LOG"; then
      printf '\n%sHint:%s network problem. Check internet access or set AURORA_MIRROR.\n' "$c_ylw" "$c_off" >&2
    fi
    if grep -q 'mount: .*permission denied\|cannot mount\|Operation not permitted' "$LOG"; then
      printf '\n%sHint:%s live-build needs full root. In Docker use --privileged (build-in-docker.sh does).\n' "$c_ylw" "$c_off" >&2
    fi
  fi
  exit "$rc"
}
trap 'on_error $LINENO' ERR

CLEAN=0
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN=1 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) die "unknown option: $arg (try --help)" ;;
  esac
done

# ---------------------------------------------------------------- preflight --
step "Checking build host"
[ "$(id -u)" -eq 0 ] || die "run as root (sudo ./build.sh), or use ./build-in-docker.sh"
[ "$(uname -m)" = "x86_64" ] || die "the build host must be x86_64 (got $(uname -m)). On Apple Silicon use ./build-in-docker.sh (slow, emulated)"

missing=()
for cmd in lb debootstrap mksquashfs xorriso apt-ftparchive curl xz python3 git; do
  command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if [ "${#missing[@]}" -gt 0 ]; then
  die "missing tools: ${missing[*]}
   Install them with:
   apt-get install live-build debootstrap squashfs-tools xorriso apt-utils curl xz-utils python3 python3-pil git \\
     isolinux syslinux-common grub-pc-bin grub-efi-amd64-bin mtools dosfstools librsvg2-bin"
fi
lb_version="$(lb --version 2>/dev/null | head -n1 || true)"
echo "live-build: ${lb_version:-unknown}"

avail_gb=$(df -Pk "$PROJECT_DIR" | awk 'NR==2 {print int($4/1024/1024)}')
if [ "$avail_gb" -lt 25 ]; then
  die "only ${avail_gb} GB free in $PROJECT_DIR; at least 25 GB is needed"
fi
echo "free disk: ${avail_gb} GB"
mem_gb=$(awk '/MemTotal/ {print int($2/1024/1024)}' /proc/meminfo)
[ "$mem_gb" -ge 4 ] || warn "only ${mem_gb} GB RAM; 4 GB or more is recommended"

# The build runs in a chroot that needs real device nodes; noexec/nodev mounts break it
if findmnt -no OPTIONS --target "$PROJECT_DIR" | grep -qE '(^|,)(nodev|noexec)(,|$)'; then
  die "$PROJECT_DIR is on a nodev/noexec filesystem; build somewhere else"
fi

# Restore executable bits (lost when the zip is extracted on some systems)
chmod +x auto/* scripts/*.sh scripts/*.py config/hooks/normal/*.hook.chroot \
  config/includes.chroot/usr/bin/* config/includes.chroot/usr/libexec/aurora/* test-in-qemu.sh build-in-docker.sh

# ------------------------------------------------------------ package check --
if [ "${SKIP_PACKAGE_CHECK:-0}" = 1 ]; then
  warn "skipping package check (SKIP_PACKAGE_CHECK=1)"
  : > config/package-lists/zz-optional.list.chroot
else
  step "Checking package names against Debian trixie"
  scripts/check-packages.sh
fi

# ---------------------------------------------------------- live boot menu --
step "Branding the live ISO boot menus"
scripts/brand-live-bootloaders.sh || warn "could not brand the live boot menus; the ISO will use live-build's defaults"

# ------------------------------------------------------------------- build --
step "Configuring live-build"
if [ "$CLEAN" = 1 ]; then
  lb clean --purge
else
  lb clean
fi
rm -f "$LOG"
lb config 2>&1 | tee -a "$LOG"

step "Building the ISO (this takes 30-90 minutes; full log: build.log)"
lb build 2>&1 | tee -a "$LOG"

# ------------------------------------------------------------------- output --
shopt -s nullglob
isos=( "$PROJECT_DIR"/aurora-os-"$AURORA_VERSION"-amd64.hybrid.iso "$PROJECT_DIR"/*.hybrid.iso "$PROJECT_DIR"/*.iso )
shopt -u nullglob
[ "${#isos[@]}" -gt 0 ] || die "live-build finished but no ISO was produced; see $LOG"
iso="${isos[0]}"
grep -q 'E: ' <(tail -n 5 "$LOG") && die "live-build reported an error at the end of $LOG"

mkdir -p "$OUT_DIR"
final="$OUT_DIR/aurora-os-${AURORA_VERSION}-amd64.iso"
mv -f "$iso" "$final"
( cd "$OUT_DIR" && sha256sum "$(basename "$final")" > "$(basename "$final").sha256" )
cp -f "$LOG" "$OUT_DIR/build.log"
# hand the files back to the invoking user when run with sudo
if [ -n "${SUDO_UID:-}" ]; then
  chown -R "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$OUT_DIR"
fi

size_h=$(du -h "$final" | cut -f1)
size_b=$(stat -c %s "$final")
sha=$(cut -d' ' -f1 "$final.sha256")
mins=$(( ($(date +%s) - START_TS) / 60 ))

printf '\n%s================ Aurora OS build complete ================%s\n' "$c_grn" "$c_off"
printf '  ISO     : %s\n' "$final"
printf '  Size    : %s (%s bytes)\n' "$size_h" "$size_b"
printf '  SHA256  : %s\n' "$sha"
printf '  Time    : %s min\n' "$mins"
printf '  Log     : %s\n' "$OUT_DIR/build.log"
printf '  Test    : ./test-in-qemu.sh   or attach the ISO to a VMware VM (see README.md)\n'
printf '%s==========================================================%s\n' "$c_grn" "$c_off"
