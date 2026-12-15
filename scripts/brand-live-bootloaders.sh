#!/usr/bin/env bash
# Brand the live ISO's own boot menus (GRUB for UEFI, ISOLINUX for BIOS).
#
# live-build ships its boot menu templates in /usr/share/live/build/bootloaders.
# This copies them into config/bootloaders (unless you already customised
# them) and replaces every splash image with the Aurora splash at the
# original size, so menus, colours and options stay exactly as live-build
# expects. Safe to run repeatedly.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

TEMPLATES=/usr/share/live/build/bootloaders
SPLASH=assets/generated/live-boot/splash-1920x1080.png
[ -d "$TEMPLATES" ] || { echo "E: $TEMPLATES not found (live-build not installed?)" >&2; exit 1; }
[ -f "$SPLASH" ]    || { echo "E: $SPLASH missing (run scripts/generate-assets.py)" >&2; exit 1; }

mkdir -p config/bootloaders
for d in grub-pc grub-efi isolinux syslinux_common; do
  if [ -d "$TEMPLATES/$d" ] && [ ! -e "config/bootloaders/$d/.aurora-custom" ]; then
    rm -rf "config/bootloaders/$d"
    cp -a "$TEMPLATES/$d" "config/bootloaders/$d"
  fi
done

python3 - "$SPLASH" <<'PY'
import base64, io, os, re, sys
from PIL import Image

src = Image.open(sys.argv[1]).convert("RGB")
count = 0
for root, _, files in os.walk("config/bootloaders"):
    if os.path.exists(os.path.join(root, ".aurora-custom")):
        continue
    for name in files:
        path = os.path.join(root, name)
        if name.lower() == "splash.png":
            with Image.open(path) as old:
                size = old.size
            src.resize(size, Image.LANCZOS).save(path)
            count += 1
        elif name.lower() == "splash.svg":
            text = open(path, encoding="utf-8", errors="ignore").read()
            w = re.search(r'\bwidth="(\d+)', text)
            h = re.search(r'\bheight="(\d+)', text)
            w = int(w.group(1)) if w else 640
            h = int(h.group(1)) if h else 480
            buf = io.BytesIO()
            src.resize((w, h), Image.LANCZOS).save(buf, "PNG")
            data = base64.b64encode(buf.getvalue()).decode()
            svg = (f'<?xml version="1.0" encoding="UTF-8"?>\n'
                   f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
                   f'width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
                   f'<image width="{w}" height="{h}" xlink:href="data:image/png;base64,{data}"/>\n</svg>\n')
            open(path, "w").write(svg)
            count += 1
print(f"  replaced {count} splash image(s)")
PY

# Show "Aurora OS" instead of the generic "Live system" in the menu titles
grep -rlZ 'Live system' config/bootloaders 2>/dev/null | xargs -0 -r sed -i 's/Live system/Aurora OS/g'
echo "  live boot menus branded (add a .aurora-custom file to a folder to keep your own edits)"
