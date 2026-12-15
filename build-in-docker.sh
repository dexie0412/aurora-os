#!/usr/bin/env bash
# Build the Aurora OS ISO inside Docker, from Linux, macOS or Windows (WSL2 /
# Docker Desktop). The container MUST run with --privileged: live-build mounts
# /proc, /sys and /dev inside its chroot and creates loop devices.
#
#   ./build-in-docker.sh              build (keeps a package cache in a Docker volume)
#   ./build-in-docker.sh --clean      full rebuild
#   WITH_CHROMIUM=1 ./build-in-docker.sh
#   docker volume rm aurora-os-work   reclaim the ~15 GB cache afterwards
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=aurora-os-builder
VOLUME=aurora-os-work

command -v docker >/dev/null || { echo "E: docker not found. Install Docker Desktop or Docker Engine." >&2; exit 1; }
docker info >/dev/null 2>&1 || { echo "E: the Docker daemon is not running (start Docker Desktop)." >&2; exit 1; }

platform=()
case "$(uname -m)" in
  x86_64|amd64) ;;
  *)
    echo "W: host is $(uname -m); building an amd64 image under emulation. This works but is"
    echo "   very slow (several hours). An x86_64 machine or cloud VM is much faster."
    platform=(--platform linux/amd64)
    ;;
esac

mkdir -p out
docker build ${platform[@]+"${platform[@]}"} -t "$IMAGE" .
docker volume create "$VOLUME" >/dev/null

tty=()
[ -t 0 ] && [ -t 1 ] && tty=(-it)

docker run --rm ${tty[@]+"${tty[@]}"} ${platform[@]+"${platform[@]}"} \
  --privileged \
  -v "$PWD":/src:ro \
  -v "$PWD/out":/out \
  -v "$VOLUME":/work \
  -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
  -e WITH_CHROMIUM="${WITH_CHROMIUM:-0}" \
  -e WITH_WINE="${WITH_WINE:-0}" \
  -e AURORA_VERSION="${AURORA_VERSION:-1.0}" \
  -e AURORA_MIRROR="${AURORA_MIRROR:-http://deb.debian.org/debian/}" \
  -e AURORA_SECURITY_MIRROR="${AURORA_SECURITY_MIRROR:-http://security.debian.org/debian-security/}" \
  -e SKIP_PACKAGE_CHECK="${SKIP_PACKAGE_CHECK:-0}" \
  "$IMAGE" "$@"

echo
ls -lh out/*.iso 2>/dev/null && cat out/*.sha256
