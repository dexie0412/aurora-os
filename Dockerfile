# Build environment for Aurora OS: Debian trixie with live-build.
# Use ./build-in-docker.sh rather than running this by hand: live-build needs
# a privileged container (loop devices, mounts, device nodes in a chroot).
FROM debian:trixie

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      live-build debootstrap squashfs-tools xorriso apt-utils \
      isolinux syslinux-common syslinux-utils \
      grub-pc-bin grub-efi-amd64-bin grub-efi-amd64-signed shim-signed \
      mtools dosfstools cpio zstd xz-utils rsync \
      curl ca-certificates git gnupg debian-archive-keyring \
      python3 python3-pil python3-numpy librsvg2-bin \
      procps util-linux \
 && rm -rf /var/lib/apt/lists/*

COPY scripts/docker-entrypoint.sh /usr/local/bin/aurora-docker-entrypoint
RUN chmod +x /usr/local/bin/aurora-docker-entrypoint

WORKDIR /work
ENTRYPOINT ["/usr/local/bin/aurora-docker-entrypoint"]
