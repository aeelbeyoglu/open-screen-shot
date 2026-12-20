# /// script
# requires-python = ">=3.11"
# dependencies = ["dmgbuild==2.0.0", "ds-store==1.3.4", "mac-alias==2.2.4"]
# ///
"""Build or inspect Finder's installer layout without automating Finder."""

import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from dmgbuild import build_dmg
from ds_store import DSStore
from mac_alias import Alias

VOLUME = "Open Screen Shot"
APP = VOLUME + ".app"
ARTWORK = Path(__file__).resolve().parents[1] / "Resources/Installer.svg"
WIDTH, HEIGHT = 560, 350
ORIGIN = (320, 320)
WINDOW = (WIDTH, HEIGHT + 32)  # Include Finder's title bar.
ICON_SIZE, TEXT_SIZE = 128, 15
LOCATIONS = {
    APP: (152, 175),
    "Applications": (408, 175),
    # Clear the opening view even when Finder shows hidden files.
    ".background.tiff": (124, 520),
    ".VolumeIcon.icns": (416, 520),
}


def render_background(work: Path) -> Path:
    layers = []
    for scale in (1, 2):
        layer = work / f"lake@{scale}x.tiff"
        dpi = str(72 * scale)
        subprocess.run([
            "/usr/bin/sips", "-s", "format", "tiff", "-s", "formatOptions", "lzw",
            "-z", str(HEIGHT * scale), str(WIDTH * scale),
            "-s", "dpiWidth", dpi, "-s", "dpiHeight", dpi, ARTWORK, "--out", layer,
        ], check=True, stdout=subprocess.DEVNULL)
        layers.append(layer)

    # -cat preserves both resolutions. -cathidpicheck resets the 2x layer to 72 dpi.
    background = work / "lake.tiff"
    subprocess.run(["/usr/bin/tiffutil", "-cat", *layers, "-out", background], check=True)
    return background


def build(app: Path, output: Path) -> None:
    icon = app / "Contents/Resources/OpenScreenShot.icns"
    if not icon.is_file():
        raise SystemExit(f"Missing app icon at {icon}")
    if output.exists() or output.is_symlink():
        raise SystemExit(f"Refusing to overwrite {output}")

    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as directory:
        work = Path(directory)
        settings = {
            "format": "UDZO",
            "filesystem": "HFS+",
            "shrink": False,
            "files": [(str(app), APP)],
            "symlinks": {"Applications": "/Applications"},
            "icon": str(icon),
            "background": str(render_background(work)),
            "window_rect": (ORIGIN, WINDOW),
            "show_icon_preview": True,
            "icon_size": ICON_SIZE,
            "text_size": TEXT_SIZE,
            "icon_locations": LOCATIONS,
        }
        image = work / "installer.dmg"
        build_dmg(str(image), VOLUME, settings=settings, lookForHiDPI=False)
        output.hardlink_to(image)


def verify(mount: Path) -> None:
    for name in LOCATIONS:
        if not (mount / name).exists():
            raise SystemExit(f"Missing installer item {name}")
    with DSStore.open(str(mount / ".DS_Store"), "r") as store:
        window = store["."]["bwsp"]
        view = store["."]["icvp"]
        background = Alias.from_bytes(view["backgroundImageAlias"])
        if (
            background.volume.name != VOLUME
            or background.target.posix_path != "/.background.tiff"
            or view["backgroundType"] != 2
        ):
            raise SystemExit("Finder background must point to the installer artwork on this volume")
        if window["WindowBounds"] != "{{%d, %d}, {%d, %d}}" % (*ORIGIN, *WINDOW):
            raise SystemExit("Unexpected installer window dimensions")
        if any(window[key] for key in ("ShowToolbar", "ShowSidebar", "ShowStatusBar", "ShowPathbar")):
            raise SystemExit("Unexpected Finder bars in installer window")
        if (
            store["."]["icvl"] != (b"type", b"icnv")
            or view["arrangeBy"] != "none"
            or not view["labelOnBottom"]
            or view["iconSize"] != ICON_SIZE
            or view["textSize"] != TEXT_SIZE
        ):
            raise SystemExit("Unexpected Finder icon view settings")
        for name, center in LOCATIONS.items():
            if store[name]["Iloc"] != center:
                raise SystemExit(f"Unexpected Finder position for {name}")
    print("Verified installer window, background and icon positions")


if __name__ == "__main__":
    match sys.argv[1:]:
        case ["--verify", mount]:
            verify(Path(mount))
        case [app, output] if output.endswith(".dmg"):
            build(Path(app).resolve(), Path(output).absolute())
        case _:
            raise SystemExit("Usage: dmg-layout.py APP OUTPUT.dmg | --verify MOUNT")
