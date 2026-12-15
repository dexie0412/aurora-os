#!/usr/bin/env bash
# Runs inside the builder container.
#  /src  : the project, bind-mounted from the host (read-only is fine)
#  /work : a Docker volume with a native Linux filesystem; the build happens
#          here because live-build needs device nodes and hard links, which
#          host bind mounts on macOS/Windows don't support.
#  /out  : bind mount on the host that receives the finished ISO
set -euo pipefail
[ -d /src ] || { echo "E: /src is not mounted" >&2; exit 1; }
mkdir -p /work/aurora-os /out
# Sync the project (keeping live-build's cache in the volume between builds)
rsync -a --delete \
  --exclude /cache --exclude /chroot --exclude /binary --exclude /.build \
  --exclude /out --exclude '*.iso' --exclude build.log \
  /src/ /work/aurora-os/
cd /work/aurora-os
./build.sh "$@"
cp -f out/*.iso out/*.sha256 out/build.log /out/
if [ -n "${HOST_UID:-}" ]; then chown "${HOST_UID}:${HOST_GID:-$HOST_UID}" /out/* || true; fi
echo "ISO copied to the host folder ./out"
