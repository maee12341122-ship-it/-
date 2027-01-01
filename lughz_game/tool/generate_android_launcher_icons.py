#!/usr/bin/env python3
"""Generate Android launcher PNGs from the approved LUGHZ icon source."""
from pathlib import Path
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tool" / "branding" / "lughz_icon_blue_512.png"
RES = ROOT / "android" / "app" / "src" / "main" / "res"

if not SOURCE.is_file():
    sys.exit(
        "ERROR: Missing approved blue icon. Upload the supplied image to "
        "lughz_game/tool/branding/lughz_icon_blue_256.png, then run the workflow again."
    )

with Image.open(SOURCE) as source:
    icon = source.convert("RGBA")
    if icon.width != icon.height:
        sys.exit("ERROR: Launcher source must be square.")
    if icon.width < 192:
        sys.exit("ERROR: Launcher source must be at least 192x192 pixels.")

sizes = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

for folder, size in sizes.items():
    target_dir = RES / folder
    target_dir.mkdir(parents=True, exist_ok=True)
    rendered = icon.resize((size, size), Image.Resampling.LANCZOS)
    rendered.save(target_dir / "ic_launcher.png", format="PNG", optimize=True)

# Adaptive launcher icons use a full-resolution foreground and the same
# approved artwork. The Android launcher applies its own device-specific mask.
foreground_dir = RES / "drawable"
foreground_dir.mkdir(parents=True, exist_ok=True)
icon.resize((432, 432), Image.Resampling.LANCZOS).save(
    foreground_dir / "lughz_launcher_foreground.png",
    format="PNG",
    optimize=True,
)

background_dir = RES / "values"
background_dir.mkdir(parents=True, exist_ok=True)
(background_dir / "ic_launcher_background.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources>\n'
    '    <color name="ic_launcher_background">#17074F</color>\n'
    '</resources>\n',
    encoding="utf-8",
)

print("Android launcher icons generated from the approved blue artwork.")
