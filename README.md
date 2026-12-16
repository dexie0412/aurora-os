# Aurora OS

Aurora OS is a reproducible build of a Debian 13 "trixie" desktop with a Windows 11-style layout and feel. The build produces one **hybrid ISO** that boots on UEFI and on legacy BIOS. The ISO runs a live KDE Plasma 6 desktop with an **Install Aurora OS** icon and installs to disk with Calamares. It is tuned for VMware Workstation and Fusion.

> "Aurora OS" is a placeholder name. All artwork here is original: the logo, wallpapers and splash screens are drawn by `scripts/generate-assets.py`. The project uses no Microsoft names, logos, fonts, wallpapers or icons.

| | |
|---|---|
| Base | Debian 13 trixie, amd64 (stable + updates + security) |
| ISO tooling | Debian `live-build` |
| Installer | Calamares 3.3 with Aurora branding, guided partitioning, user, timezone and keyboard setup |
| Desktop | KDE Plasma 6 on Wayland by default, with a "Plasma (X11)" session as fallback. SDDM login screen |
| Theme | Fluent KDE (rounded variant), Fluent icons and Fluent cursors, pinned upstream commits (GPL-3.0) |
| VMware | `open-vm-tools`, `open-vm-tools-desktop`, the `vmwgfx` kernel driver and Mesa SVGA3D |
| Browser | Firefox ESR, the default and pinned to the taskbar. Chromium optional |

---

## 1. Plan

1. **live-build config** (`auto/config`, `config/`) describes a trixie live system: package lists, chroot hooks, and file overlays in `includes.chroot`.
2. **Hooks** run inside the image while it is being built. They brand `os-release`, fetch and install the Fluent themes from GitHub pinned by commit SHA, build the SDDM theme, set the Plymouth splash, generate GRUB fonts, configure the firewall, updates and Flathub, merge the colour scheme into `/etc/skel`, and stage the Calamares config.
3. **`/etc/skel/.config`** holds the declarative KDE configuration: taskbar layout, shortcuts, KWin, colours, icons and default apps. Every new user, including the live user, starts with these files.
4. **Look-and-feel packages** `org.aurora.desktop` and `org.aurora.desktop.dark` carry the same layout as a Plasma layout script. They are the fallback, applied by `aurora-firstlogin` the first time a user logs in.
5. **Calamares** copies the live image to disk. It then installs the right GRUB package: for UEFI (with shim) from the ISO's own package pool, offline; for BIOS, grub-pc is downloaded when online (otherwise the already-present grub-pc-bin is used), removes the live-only packages and writes the bootloader.
6. **`build.sh`** first checks every package name against the real trixie archive, then brands the live boot menus, runs live-build and prints the ISO path, size and SHA256.

## 2. File tree

```
aurora-os/
├── build.sh                      one-command build (root, amd64 Debian/Ubuntu host)
├── build-in-docker.sh            same build in a --privileged Docker container (any OS)
├── Dockerfile                    trixie + live-build build environment
├── test-in-qemu.sh               quick boot test without VMware (UEFI/BIOS, KVM/HVF)
├── README.md  LICENSE  .gitignore
├── auto/
│   ├── config                    lb config options (suite, areas, bootloaders, boot params)
│   └── clean
├── scripts/
│   ├── check-packages.sh         validates package lists against trixie; filters optional lists
│   ├── brand-live-bootloaders.sh puts the Aurora splash on the live GRUB/ISOLINUX menus
│   ├── docker-entrypoint.sh      runs inside the builder container
│   └── generate-assets.py        draws wallpapers, logo PNGs, splash and installer images
├── assets/
│   ├── src/aurora-logo.svg, aurora-start.svg
│   └── generated/                README previews + live boot splash images
└── config/
    ├── archives/aurora.pref.chroot          keeps calamares-settings-debian out
    ├── package-lists/
    │   ├── 10-base.list.chroot              live-boot, sudo, locales, tools, filesystems
    │   ├── 20-desktop.list.chroot           Plasma 6, KWin Wayland/X11, SDDM, Plymouth, fonts
    │   ├── 30-apps.list.chroot              Firefox ESR, Dolphin, Kate, Konsole, KCalc, Gwenview,
    │   │                                    Okular, Ark, VLC, LibreOffice, System Monitor, Discover+Flatpak
    │   ├── 40-system.list.chroot            NetworkManager, PipeWire, CUPS, unattended-upgrades,
    │   │                                    ufw, open-vm-tools(-desktop), Mesa, GRUB -bin packages
    │   ├── 50-installer.list.chroot         Calamares
    │   └── 60-pool.list.binary              grub-efi-amd64(+signed), shim-signed → ISO /pool (BIOS: grub-pc online)
    ├── package-lists.optional/              desktop extras, chromium.list, wine.list
    ├── hooks/normal/
    │   ├── 0100-aurora-branding.hook.chroot os-release / issue / lsb-release
    │   ├── 0200-fluent-themes.hook.chroot   Fluent KDE + icons + cursors (pinned commits)
    │   ├── 0300-sddm-theme.hook.chroot      "aurora" SDDM theme derived from Breeze
    │   ├── 0400-plymouth.hook.chroot        default splash + initramfs (incl. vmwgfx)
    │   ├── 0500-grub-theme.hook.chroot      GRUB .pf2 fonts
    │   ├── 0600-system-defaults.hook.chroot ufw, auto-updates, Flathub, services, browser
    │   ├── 0650-skel-colors.hook.chroot     FluentLight colours into /etc/skel kdeglobals
    │   ├── 0700-calamares.hook.chroot       /usr/share/aurora/calamares → /etc/calamares
    │   └── 0900-cleanup.hook.chroot
    └── includes.chroot/                     files copied verbatim into the image
        ├── etc/skel/.config/                kdeglobals, kwinrc, kglobalshortcutsrc,
        │                                    plasma-org.kde.plasma.desktop-appletsrc, plasmashellrc,
        │                                    plasmarc, kactivitymanagerdrc, kcminputrc, ksplashrc,
        │                                    kscreenlockerrc, ksmserverrc, dolphinrc, konsolerc,
        │                                    mimeapps.list, gtk-3.0/gtk-4.0 settings.ini
        ├── etc/default/grub.d/aurora.cfg    GRUB theme, "quiet splash", timeout
        ├── etc/sddm.conf.d/10-aurora.conf   theme, cursor, font
        ├── etc/firefox/policies/policies.json   homepage, telemetry off, DuckDuckGo
        ├── etc/vmware-tools/tools.conf      resolutionKMS (auto-resize)
        ├── etc/systemd/system/              aurora-firstboot, aurora-live-autologin
        ├── etc/xdg/autostart/               aurora-firstlogin, live installer icon
        ├── usr/bin/aurora-firstlogin, aurora-install
        ├── usr/libexec/aurora/              Calamares helpers, firstboot, live helpers
        ├── usr/share/aurora/calamares/      settings.conf, modules/*.conf, branding/aurora/
        ├── usr/share/plasma/look-and-feel/  org.aurora.desktop(.dark): defaults, layout JS, splash
        ├── usr/share/wallpapers/Aurora/     light + dark "Aurora Bloom", 4K and 1080p
        ├── usr/share/plymouth/themes/aurora/
        ├── usr/share/grub/themes/aurora/
        ├── usr/share/sddm/themes/aurora-assets/
        ├── usr/share/applications/          Install, Search, Task View launchers
        └── usr/share/icons/hicolor/         aurora-logo, aurora-start, aurora-install
```

## 3. Building

### Requirements

| | Minimum | Recommended |
|---|---|---|
| Host | x86_64 Linux (Debian 12/13, Ubuntu 22.04+) or any OS with Docker | Debian 13 or Docker on an x86_64 machine |
| Free disk | 25 GB | 40 GB (package cache + chroot + ISO) |
| RAM | 4 GB | 8 GB |
| Network | about 3 GB of downloads on the first build | fast connection or a local Debian mirror |
| Time | 30–60 min (fast machine, warm cache) | first build 45–90 min. Emulated on Apple Silicon: several hours |

The ISO comes out at roughly 3.5–4.5 GB.

### Option 0: let GitHub build it (no setup on your computer)

This repository contains a GitHub Actions workflow (`.github/workflows/build-iso.yml`). It builds the ISO on GitHub's servers on every push to `main`, or when you start it by hand: **Actions → Build Aurora OS ISO → Run workflow**. A build takes about 1–1.5 hours.

The result appears under **Releases** as `aurora-os-1.0-amd64.iso.part0`, `.part1`, ... plus a `.sha256` file. GitHub limits release files to 2 GiB, so the ISO is split. Download all parts into one folder and join them:

```
Windows (Command Prompt):  copy /b aurora-os-1.0-amd64.iso.part0 + aurora-os-1.0-amd64.iso.part1 + aurora-os-1.0-amd64.iso.part2 aurora-os-1.0-amd64.iso
Linux / macOS:             cat aurora-os-1.0-amd64.iso.part* > aurora-os-1.0-amd64.iso
```

If a build fails, open the run in the Actions tab; the log of the "Build the ISO" step shows the error, and `build.log` is attached to the run.

### Option A: natively on Debian or Ubuntu (fastest)

```bash
sudo apt install live-build debootstrap squashfs-tools xorriso isolinux syslinux-common \
     grub-pc-bin grub-efi-amd64-bin mtools dosfstools curl xz-utils git apt-utils \
     python3 python3-pil librsvg2-bin
sudo ./build.sh                  # or: sudo ./build.sh --clean  for a from-scratch rebuild
```

Use live-build from Debian 13, or a version at least as new. Older live-build versions don't know trixie well. On Ubuntu, the Docker route is the safest.

### Option B: Docker (Linux, macOS, Windows)

```bash
./build-in-docker.sh
```

* The container runs with **`--privileged`**. live-build mounts `/proc`, `/sys` and `/dev` in a chroot and uses loop devices, which isn't possible otherwise.
* The build runs in a Docker volume (`aurora-os-work`), because bind-mounted host folders on macOS and Windows can't hold device nodes. The finished ISO is copied to `./out/`. Remove the cache with `docker volume rm aurora-os-work`.
* **Windows:** install Docker Desktop with the WSL2 backend, open an Ubuntu (WSL) terminal, clone or unzip the project *inside the WSL filesystem* (for example `~/aurora-os`, not `/mnt/c/...`), and run `./build-in-docker.sh`.
* **macOS on Apple Silicon:** this works through amd64 emulation but is very slow. An x86_64 machine or a cloud VM is a much better choice.

### Build options

| Variable | Effect |
|---|---|
| `WITH_CHROMIUM=1` | also install Chromium |
| `WITH_WINE=1` | also install Wine and winetricks (see limitations) |
| `AURORA_MIRROR=http://…/debian/` | use a closer or local Debian mirror |
| `AURORA_VERSION=1.1` | version string in the ISO name and branding |
| `SKIP_PACKAGE_CHECK=1` | skip the package-name check (offline mirror setups) |

### Output

```
out/aurora-os-1.0-amd64.iso
out/aurora-os-1.0-amd64.iso.sha256
out/build.log
```

`build.sh` ends with a summary of the ISO path, size in human and byte form, SHA256 and build time. If the build fails, it prints the last 40 log lines and a hint for common causes: a missing package, the network, or missing privileges.

### Quick test without VMware

```bash
./test-in-qemu.sh              # UEFI live boot with a 40 GB test disk (KVM if available)
./test-in-qemu.sh --bios       # legacy BIOS path
./test-in-qemu.sh --vmware     # emulate VMware's SVGA adapter to exercise vmwgfx
./test-in-qemu.sh --disk       # boot the installed test disk
./test-in-qemu.sh --reset      # start over
```

## 4. VMware setup

VMware Workstation Pro is now free for personal use and replaces Workstation Player; the steps are the same in both. **VMware Fusion only runs Aurora on Intel Macs**: Fusion on Apple Silicon can't run x86_64 guests.

### Workstation Pro / Player (Windows, Linux)

1. **File → New Virtual Machine → Custom (advanced)** → Next.
2. Hardware compatibility: the newest offered (Workstation 17.x).
3. **Installer disc image file (iso)** → browse to `aurora-os-1.0-amd64.iso`. If Workstation says it can't detect the OS, that's expected.
4. **Guest operating system: Linux**, version **"Debian 12.x 64-bit"**. On builds that list it, choose "Debian 13.x 64-bit"; otherwise choose **"Other Linux 6.x kernel 64-bit"**.
5. **Firmware type: UEFI.** Leave **Secure Boot unchecked** for the first test; see section 7.
6. Processors: **2 or more** cores in total (for example 1 processor × 2 cores, 4 is better).
7. Memory: **4096 MB** or more (8192 MB is comfortable).
8. Network: **NAT**.
9. I/O controller and disk type: defaults (LSI Logic SAS / NVMe or SCSI). New disk of **40 GB**, either as a single file or split.
10. Finish, then open **Edit virtual machine settings**:
    * **Display → Accelerate 3D graphics: on.** Graphics memory: 1 GB or more (8 GB max). Set Monitors to "Use host setting".
    * **CD/DVD**: "Connect at power on" ticked, with the ISO selected.
    * **USB Controller**: USB 3.1.
11. Power on.

### Fusion (Intel Mac)

1. **File → New → Install from disc or image** → drag in the ISO.
2. Operating system: **Linux → Debian 12.x 64-bit**, or "Other Linux 6.x kernel 64-bit".
3. **Firmware: UEFI** (Legacy BIOS also works).
4. **Customize Settings** → Processors & Memory: 2+ cores, 4096 MB+. Display: **Accelerate 3D Graphics on**, and turn on "Use full resolution for Retina display" if you want HiDPI. Hard Disk: 40 GB.
5. Start the VM.

## 5. Live session and installation

The ISO boots straight into the live desktop, logged in automatically.

| | |
|---|---|
| Live user | **`aurora`** |
| Live password | **`live`** (needed only if you lock the screen or use `sudo` in a terminal) |
| Hostname | `aurora` |

### Install walkthrough

1. Double-click **Install Aurora OS** on the desktop, or find it in Start.
2. **Welcome**: pick a language. The checks for disk (25 GB), RAM (2 GB) and root must pass. The internet check is only a warning.
3. **Location**: region and timezone, detected automatically when online.
4. **Keyboard**: model and layout, with a test field.
5. **Partitions**: pick **Erase disk** (ext4, or btrfs if you change the type). For UEFI, Calamares creates a 512 MiB EFI partition automatically. Swap is provided by zram, so "No swap" is the default. Manual partitioning is available.
6. **Users**: your name, login name, computer name and password, with an optional "Log in automatically". Your user gets `sudo` rights; the root account stays locked.
7. **Summary** → **Install**. The slideshow plays while the image is copied, which takes about 5–10 min. Calamares then installs GRUB from the ISO (UEFI with shim, or BIOS), removes the live-only packages and rebuilds the initramfs.
8. **Done** → tick **Restart now**, close the installer, then remove or disconnect the ISO in the VM settings so the VM boots from disk.

### Post-install checks

After the restart you'll see: the Aurora GRUB menu → the Plymouth splash → the SDDM login → the Plasma desktop.

* [ ] **Desktop**: centred taskbar with Start, Search, Task View, Files, Firefox, Settings and Terminal. Tray, clock with date and notifications on the right.
* [ ] **Browser works**: Firefox ESR opens the DuckDuckGo homepage.
* [ ] **Internet works**: `ping -c3 debian.org` in Konsole, or check the network icon in the tray.
* [ ] **Display resizes with the window**: resize the VMware window, or toggle full screen, and the desktop resolution follows within a second or two.
* [ ] **Super** opens Start. **Super+E** opens Dolphin. **Super+L** locks.
* [ ] `systemctl status open-vm-tools` is active. `lsmod | grep vmwgfx` shows the driver.
* [ ] `glxinfo -B | grep renderer` shows `SVGA3D` when 3D acceleration works. `llvmpipe` means software rendering.
* [ ] `sudo ufw status` → `Status: active`.
* [ ] Discover opens and shows Flathub under **Settings**.
* [ ] `systemctl status unattended-upgrades` is active.

### Keyboard shortcuts

| Shortcut | Action |
|---|---|
| Super | Start menu |
| Super+S / Alt+Space | Search (KRunner) |
| Super+E | File manager (Dolphin) |
| Super+D | Show desktop |
| Super+L | Lock |
| Super+I | Settings |
| Super+Tab | Task view (Overview) |
| Alt+Tab | Switch windows (thumbnail grid) |
| Super+← / → | Snap to the left or right half |
| Super+↑ / ↓ | Snap to the top or bottom half. After Super+← or →, this makes a **quarter** tile |
| Super+Ctrl+← / → | Top-left or top-right quarter |
| Super+Ctrl+Shift+← / → | Bottom-left or bottom-right quarter |
| Super+PgUp / PgDn | Maximize / minimize |
| Super+Shift+S | Screenshot of a region |
| Super+V | Clipboard history |
| Ctrl+Shift+Esc | System Monitor |
| Ctrl+Alt+T | Terminal |

Dragging a window to a screen edge or corner also snaps it to a half or a quarter.

### Light and dark

* **System Settings → Colors & Themes → Global Theme**: pick **Aurora Light** or **Aurora Dark**.
* From a terminal: `aurora-firstlogin --dark`, or `aurora-firstlogin --force` for light.
* **Accent colour**: System Settings → Colors & Themes → Colors → Accent color. The default is Aurora blue `#3D8BFF`.
* The wallpaper has a matching dark variant that Plasma selects with dark colour schemes.

## 6. Where the theme comes from

| Component | Source | License | How |
|---|---|---|---|
| Fluent KDE (Plasma theme, Aurorae window decorations, colour schemes, Kvantum) | https://github.com/vinceliuice/Fluent-kde, commit `44794f29c89de994b0179aebabd2f5776c90d236` (2025-11-10) | GPL-3.0 | `install.sh --round` in hook 0200 |
| Fluent icon theme | https://github.com/vinceliuice/Fluent-icon-theme, tag `2026-07-27`, commit `c70c2441bcf2ab8bbc267e55635c76d69f659a8b` | GPL-3.0 | `install.sh -d /usr/share/icons standard` |
| Fluent cursors | same repository, `cursors/` | GPL-3.0 | `cursors/install.sh` |
| Start menu | Plasma's **Kickoff** (Debian package), configured: grid of pinned apps, list of all apps, recent files and places categories, power buttons | LGPL/GPL | `appletsrc` + layout JS |
| SDDM theme "aurora" | a copy of Plasma's Breeze SDDM theme with Aurora background and logo | GPL/LGPL | hook 0300 |
| Wallpapers, logo, Plymouth, GRUB, KSplash, Calamares artwork | **original, generated by `scripts/generate-assets.py`** | CC0 | committed outputs |
| Fonts | Noto Sans (Debian `fonts-noto-core`) as the UI font; Inter is installed as an extra if trixie has it | OFL | packages |

The Fluent repositories are fetched with `git fetch <commit>` and the checked-out SHA is verified, so a rewritten upstream history fails the build instead of silently changing the theme. Provenance and licenses are copied into `/usr/share/doc/aurora-themes/` on the image. To update a theme, change the SHA in `config/hooks/normal/0200-fluent-themes.hook.chroot`.

## 7. Troubleshooting

### Black screen (after GRUB or after the splash)

1. **The live ISO doesn't show anything.** At the boot menu, highlight the entry, press **e** (GRUB) or **Tab** (ISOLINUX), remove `quiet splash`, and add `plymouth.enable=0`. Boot and read the messages.
2. **The splash shows, then black or a blinking cursor.** The Wayland session may have failed on the GPU. Switch to a text console with **Ctrl+Alt+F3**, log in (live: `aurora` / `live`) and run `journalctl -b -p err`. In the session menu at the SDDM login, choose **Plasma (X11)**. For the live session, log out first.
3. **3D acceleration** is the most common cause on VMware. Make sure *Accelerate 3D graphics* is on, and update VMware and the host GPU driver. As a test, turn 3D off: Plasma then uses software rendering, which is slow but should display.
4. **Invisible or flickering mouse pointer on Wayland under VMware**: run `echo 'KWIN_FORCE_SW_CURSOR=1' | sudo tee /etc/environment.d/90-vmware-cursor.conf` and log in again.
5. **Last resort**: add `nomodeset` to the kernel line. This gives a basic display; use the X11 session.

### No network

* VM settings: the network adapter is **Connected** and set to **NAT** (Bridged needs a DHCP server on your LAN).
* In the guest, run `nmcli device status`. The wired device should be `connected`. If it isn't: `sudo systemctl restart NetworkManager`, or click the tray network icon and enable the connection.
* `ip addr` with no address points to a host-side problem. In Workstation, use **Edit → Virtual Network Editor → Restore Defaults**.
* The firewall only blocks *incoming* connections, so it won't stop browsing. To rule it out, run `sudo ufw disable`, test, then `sudo ufw enable`.
* DNS: `resolvectl status`, or `ping 1.1.1.1` compared with `ping debian.org`.

### Low resolution, or the display doesn't follow the window

* `lsmod | grep vmwgfx` should list the driver, and `systemctl status open-vm-tools` should be active.
* Workstation: **View → Autosize → Autofit Guest**. Fusion: **View → Resize Virtual Machine → Fit Window**, plus the Retina option for HiDPI.
* Check that `/etc/vmware-tools/tools.conf` contains `[resolutionKMS] enable=true`, then `sudo systemctl restart open-vm-tools`.
* If it still doesn't resize, set the resolution in **System Settings → Display & Monitor**. Logging into **Plasma (X11)** also uses the classic `vmware-user` resize path.
* HiDPI: System Settings → Display & Monitor → Scale 150–200 %.

### Secure Boot

* The live ISO is built with `--uefi-secure-boot auto`, so live-build uses Debian's signed shim and GRUB. The installer installs `shim-signed` and `grub-efi-amd64-signed` on UEFI systems, and Debian's kernel is signed. In principle this boots with VMware's "Enable secure boot" option on. **This path hasn't been tested on every VMware version.** If the VM refuses to boot, says "Access denied", or drops to a UEFI shell, turn Secure Boot off: VM settings → Options → Advanced → uncheck *Enable secure boot*.
* The EFI directory is named `EFI/debian`, because Debian's signed GRUB looks for its config there. The fallback `EFI/BOOT/BOOTX64.EFI` is also written. The menu itself is branded "Aurora OS".
* Third-party kernel modules, such as VirtualBox or NVIDIA drivers, need MOK enrolment under Secure Boot. That doesn't apply to VMware guests, which need none.

### The build fails

* `E: package 'x' does not exist in trixie` comes from `scripts/check-packages.sh`. Remove or rename the package in `config/package-lists/`.
* `could not download https://github.com/vinceliuice/...` means the build machine needs to reach GitHub; hook 0200 retries 3 times.
* `mount: permission denied` in Docker means the container isn't privileged; use `build-in-docker.sh`.
* `No space left on device`: you need 25 GB or more. `sudo ./build.sh --clean` frees old state.
* Full details are in `build.log`. The chroot stays in `chroot/` for inspection until the next `lb clean`.

## 8. Known limitations

These are stated plainly:

* **Not yet built end to end.** These files were written and statically checked (shell syntax and shellcheck, JSON/YAML parsing) in an environment with no access to the Debian mirrors and no privileged containers. Every file is complete, and the package names are checked against trixie at build time. The theme commits are pinned and verified, and the shell scripts pass syntax checks. Still, the first real build may surface small issues that only an actual build reveals, such as a renamed Debian package, a Calamares 3.3 config key, or Plasma rejecting part of the hand-written `appletsrc`. The fallbacks are designed for that: optional packages are filtered, and `aurora-firstlogin` resets the layout from the look-and-feel package if the taskbar didn't come up. `build.log` and `~/.cache/aurora-firstlogin.log` show what happened.
* **It runs Linux software, not Windows software.** Windows `.exe` and `.msi` programs don't run natively. `WITH_WINE=1` adds Wine, and **Bottles** can be installed from Flathub in Discover. Many apps work that way, but games with anti-cheat, Microsoft 365 desktop apps, Adobe CC and drivers won't.
* **It looks like Windows 11 but isn't identical.** Kickoff has a pinned grid, an all-apps list, recent files and power buttons, but not Windows' "Recommended" tiles with suggestions. There are no Widgets board, Copilot or Snap Layouts hover popup (snapping works through shortcuts and edge or corner drags). Windows have rounded title-bar corners from the Fluent decoration, but **rounded bottom corners on every window** need a third-party KWin effect that isn't included.
* **VMware host↔guest clipboard and drag & drop** are reliable only in the **Plasma (X11)** session. Under Wayland, `vmware-user` runs through XWayland and only partly works. Display auto-resize works in both sessions.
* **Fusion on Apple Silicon** can't run this amd64 system. An arm64 build would need a separate live-build config (`--architecture arm64`, `grub-efi-arm64`, no ISOLINUX).
* **No full-disk encryption** in the guided installer by default (`enableLuksAutomatedPartitioning: false`) to keep the boot chain simple. It can be enabled in `partition.conf`, and the Plymouth theme already has a password prompt.
* **Kvantum and the Aurorae decorations** are optional packages: if trixie doesn't provide them, the build continues with the Breeze widget style and Breeze window decoration. The look is close but less Fluent.
* **Placeholder URLs** (`example.org`) in `os-release` and Calamares branding should be replaced.
* Firefox ESR follows Mozilla's Extended Support Release cycle, so features arrive later than in regular Firefox.
* The ISO is large (about 4 GB), mainly because of LibreOffice and Plasma's recommended packages.

## 9. Suggested next steps

1. **Run a first build and boot it in QEMU** (`./test-in-qemu.sh --vmware`), then in VMware. Fix anything `build.log` reports.
2. **Package the branding as `.deb`s** (`aurora-branding`, `aurora-desktop-settings`) in your own APT repository. Theme and branding updates then reach installed systems, which `/etc/skel` alone can't do.
3. **Add an "Aurora Welcome" app** for the first login: choose light or dark, accent colour and Flathub apps.
4. **Translate** the Calamares slideshow and set more `locales=` options on the live boot menu.
5. **Reproducible builds:** pin the archive date with `snapshot.debian.org` via `AURORA_MIRROR`, and add CI (GitHub Actions with `--privileged` runners) that builds and boots the ISO headlessly with QEMU and a screenshot check.
6. **Optional polish:** a third-party rounded-corners KWin effect, a Windows 11-style Start menu plasmoid from the KDE Store (pin it like the Fluent themes), and Secure Boot testing across VMware versions.
7. **Encryption:** enable LUKS in `partition.conf`, add the `luksbootkeyfile` and `initramfscfg` modules to `settings.conf`, and test the Plymouth password prompt.

## 10. Licenses

Build scripts and configuration: MIT. Artwork: CC0. QML: GPL-3.0-or-later. Fluent themes: GPL-3.0, from upstream. Everything else is Debian packages under their own licenses. See `LICENSE`.
