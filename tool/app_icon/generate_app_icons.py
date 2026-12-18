#!/usr/bin/env python3
"""Regenerate S.E.S. app icons.

Two steps:

  master     Owner artwork (rounded gold frame on a white margin)
             -> assets/branding/app_icon_master.png (1024x1024, full-bleed
             square: the white margin and the gold frame are cropped off,
             and the navy background is extended into the four corners).
  small      assets/branding/app_icon_master.png
             -> assets/branding/app_icon_small_master.png (512x512): the
             simplified artwork for 16px and 20px icons, Hiyori's face on top
             and the S.E.S. letters across the bottom, both enlarged so they
             stay readable when squeezed into a few pixels.
  platforms  assets/branding/app_icon_master.png -> every platform icon
             (iOS, Android legacy + adaptive, Web/PWA, macOS, Windows);
             sizes of SMALL_MAX_PX and below come from the small master.

Usage (from the repository root, Pillow + numpy required):

  python3 tool/app_icon/generate_app_icons.py master \
      assets/branding/source/app_icon_redesign_B_2026-12-18.webp
  python3 tool/app_icon/generate_app_icons.py small
  python3 tool/app_icon/generate_app_icons.py platforms
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
MASTER = ROOT / "assets/branding/app_icon_master.png"
SMALL_MASTER = ROOT / "assets/branding/app_icon_small_master.png"
# Icons this many pixels wide or smaller use SMALL_MASTER (Owner decision
# 2026-12-18: a simplified version for 16px and 20px).
SMALL_MAX_PX = 20

# Boxes on the 1024px master for the small artwork.
SMALL_FACE_BOX = (334, 150, 719, 540)  # Hiyori's face and the hair around it
SMALL_SES_BOX = (150, 668, 904, 909)  # the S.E.S. letters

# Inner navy panel of the 1600x1600 Owner artwork, just inside the gold
# frame's dark outline (measured on the 2026-12-18 redesign B image).
SRC_SIZE = 1600
CROP_BOX = (108, 104, 1492, 1488)  # 1384 x 1384
# The panel's rounded corners: arc centres (source px) and the radius up to
# which the navy is clean. Past it come the frame's light bevel (~204-228)
# and the gold frame itself (~234+), so everything beyond CLEAN_R in each
# corner quadrant is repainted with the surrounding navy.
CORNER_CENTRES = ((332, 324), (1263, 324), (332, 1280), (1263, 1280))
CLEAN_R = 196
FEATHER = 10  # px over which the repainted navy blends into the original
SAMPLE_BAND = 70  # px inside CLEAN_R used to model the corner's navy

# Solid colour behind the artwork on adaptive / maskable icons. Taken from
# the darkest navy at the master's edges so the seam does not show.
ICON_BG = (3, 22, 62)


def _is_navy(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (b > r + 25) & (r < 60) & (b > 40) & (g < 80)


def _fit_quadratic(xs, ys, vals):
    a = np.stack([np.ones_like(xs), xs, ys, xs * xs, xs * ys, ys * ys], axis=1)
    coef, *_ = np.linalg.lstsq(a, vals, rcond=None)
    return coef


def _eval_quadratic(coef, xs, ys):
    a = np.stack([np.ones_like(xs), xs, ys, xs * xs, xs * ys, ys * ys], axis=1)
    return a @ coef


def build_master(src: Path) -> None:
    im = Image.open(src).convert("RGB")
    if im.size != (SRC_SIZE, SRC_SIZE):
        im = im.resize((SRC_SIZE, SRC_SIZE), Image.LANCZOS)
    img = np.asarray(im).astype(np.float64)
    out = img.copy()
    yy, xx = np.mgrid[0:SRC_SIZE, 0:SRC_SIZE].astype(np.float64)
    navy = _is_navy(img)
    filled = 0
    for cx, cy in CORNER_CENTRES:
        sx = -1 if cx < SRC_SIZE / 2 else 1
        sy = -1 if cy < SRC_SIZE / 2 else 1
        quad = ((xx - cx) * sx >= 0) & ((yy - cy) * sy >= 0)
        dist = np.hypot(xx - cx, yy - cy)
        sample = quad & (dist > CLEAN_R - SAMPLE_BAND) & (dist <= CLEAN_R - 4) & navy
        nx = (xx[sample] - cx) / 100.0
        ny = (yy[sample] - cy) / 100.0
        region = quad & (dist > CLEAN_R - FEATHER)
        rx = (xx[region] - cx) / 100.0
        ry = (yy[region] - cy) / 100.0
        # Model each channel, but clamp the extrapolation between the darker
        # and the median navy of the sample: the panel darkens towards its
        # edges, so the corner must never come out lighter than its rim.
        model = np.empty((rx.size, 3))
        for ch in range(3):
            vals = img[..., ch][sample]
            coef = _fit_quadratic(nx, ny, vals)
            model[:, ch] = np.clip(
                _eval_quadratic(coef, rx, ry),
                np.percentile(vals, 5), np.percentile(vals, 50),
            )
        t = np.clip((dist[region] - (CLEAN_R - FEATHER)) / FEATHER, 0.0, 1.0)
        t = t * t * (3 - 2 * t)
        out[region] = img[region] * (1 - t[:, None]) + model * t[:, None]
        filled += int(region.sum())
    res = Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), "RGB")
    res = res.crop(CROP_BOX).resize((1024, 1024), Image.LANCZOS)
    res.save(MASTER, optimize=True)
    print(f"wrote {MASTER.relative_to(ROOT)} (repainted {filled} corner px)")


_SMALL_CACHE: list[Image.Image] = []


def _small_master() -> Image.Image:
    if not _SMALL_CACHE:
        _SMALL_CACHE.append(Image.open(SMALL_MASTER).convert("RGB"))
    return _SMALL_CACHE[0]


def _feather_mask(size: tuple[int, int], frac: float) -> Image.Image:
    """Alpha that fades the outer `frac` of each side to transparent."""
    w, h = size

    def ramp(n: int) -> np.ndarray:
        i = np.arange(n, dtype=np.float64) + 0.5
        e = np.clip(np.minimum(i, n - i) / max(1.0, n * frac), 0.0, 1.0)
        return e * e * (3 - 2 * e)

    return Image.fromarray(np.uint8(np.outer(ramp(h), ramp(w)) * 255 + 0.5), "L")


def build_small() -> None:
    master = Image.open(MASTER).convert("RGB")
    n = 512
    canvas = Image.new("RGB", (n, n), ICON_BG)
    ses = master.crop(SMALL_SES_BOX)
    ses_h = round(n * ses.size[1] / ses.size[0])
    face = master.crop(SMALL_FACE_BOX)
    # The face overlaps the top 15% of the letters' strip, where the strip
    # is still fading in, so the two read as one picture.
    face_h = n - ses_h + round(ses_h * 0.15)
    face_w = round(face_h * face.size[0] / face.size[1])
    face = face.resize((face_w, face_h), Image.LANCZOS)
    canvas.paste(face, ((n - face_w) // 2, 0), _feather_mask(face.size, 0.12))
    ses = ses.resize((n, ses_h), Image.LANCZOS)
    canvas.paste(ses, (0, n - ses_h), _feather_mask(ses.size, 0.04))
    canvas.save(SMALL_MASTER, optimize=True)
    print(f"wrote {SMALL_MASTER.relative_to(ROOT)}")


def _square(master: Image.Image, size: int) -> Image.Image:
    if size <= SMALL_MAX_PX and master is not _small_master():
        master = _small_master()
    img = master.resize((size, size), Image.LANCZOS)
    if size <= 64:
        # Light sharpening keeps Hiyori's eyes and the S.E.S. letters crisp
        # once the artwork is squeezed into a few dozen pixels.
        img = img.filter(ImageFilter.UnsharpMask(radius=0.7, percent=70, threshold=0))
    return img


def _inset(master: Image.Image, size: int, art_ratio: float) -> Image.Image:
    """Artwork scaled to art_ratio of the canvas, centred on ICON_BG.

    The outer 3% of the artwork fades into ICON_BG so its square edge does
    not show as a seam on the launcher's mask.
    """
    canvas = Image.new("RGB", (size, size), ICON_BG)
    art = round(size * art_ratio)
    off = (size - art) // 2
    ramp = max(1.0, art * 0.03)
    idx = np.arange(art, dtype=np.float64)
    edge = np.minimum(idx + 0.5, art - idx - 0.5) / ramp
    edge = np.clip(edge, 0.0, 1.0)
    edge = edge * edge * (3 - 2 * edge)
    alpha = np.outer(edge, edge)
    mask = Image.fromarray(np.uint8(alpha * 255 + 0.5), "L")
    canvas.paste(master.resize((art, art), Image.LANCZOS), (off, off), mask)
    return canvas


def _save(img: Image.Image, rel: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    print(f"wrote {rel} {img.size[0]}x{img.size[1]}")


def build_platforms() -> None:
    master = Image.open(MASTER).convert("RGB")

    # iOS: sizes and file names come from the asset catalogue itself.
    ios_dir = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ROOT / ios_dir / "Contents.json").read_text())
    for entry in contents["images"]:
        pt = float(entry["size"].split("x")[0])
        px = round(pt * int(entry["scale"].rstrip("x")))
        _save(_square(master, px), f"{ios_dir}/{entry['filename']}")

    # macOS: same, full-bleed square like every other platform.
    mac_dir = "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ROOT / mac_dir / "Contents.json").read_text())
    done = set()
    for entry in contents["images"]:
        if entry["filename"] in done:
            continue
        done.add(entry["filename"])
        pt = float(entry["size"].split("x")[0])
        px = round(pt * int(entry["scale"].rstrip("x")))
        _save(_square(master, px), f"{mac_dir}/{entry['filename']}")

    # Android legacy launcher icon (full-bleed square).
    densities = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}
    res = "android/app/src/main/res"
    for name, scale in densities.items():
        _save(_square(master, round(48 * scale)), f"{res}/mipmap-{name}/ic_launcher.png")
        # Adaptive icon foreground (API 26+): 108dp canvas of which the
        # launcher shows the centre 72dp; the artwork fills the 66dp safe
        # zone so even a circular mask keeps "mile" and "tory" whole.
        _save(_inset(master, round(108 * scale), 66 / 108), f"{res}/mipmap-{name}/ic_launcher_foreground.png")

    # Web / PWA.
    _save(_square(master, 32), "web/favicon.png")
    _save(_square(master, 192), "web/icons/Icon-192.png")
    _save(_square(master, 512), "web/icons/Icon-512.png")
    # Maskable: safe zone is the centre circle of 80% diameter.
    _save(_inset(master, 192, 0.75), "web/icons/Icon-maskable-192.png")
    _save(_inset(master, 512, 0.75), "web/icons/Icon-maskable-512.png")

    # Windows .ico (largest first so Pillow embeds every listed size).
    ico_sizes = [256, 128, 64, 48, 40, 32, 24, 20, 16]
    ico = ROOT / "windows/runner/resources/app_icon.ico"
    frames = [_square(master, s) for s in ico_sizes]
    frames[0].save(
        ico, format="ICO", sizes=[(s, s) for s in ico_sizes], append_images=frames[1:]
    )
    print(f"wrote {ico.relative_to(ROOT)} sizes={ico_sizes}")


def main(argv: list[str]) -> int:
    if len(argv) >= 2 and argv[1] == "master" and len(argv) == 3:
        build_master(Path(argv[2]))
        return 0
    if len(argv) == 2 and argv[1] == "small":
        build_small()
        return 0
    if len(argv) == 2 and argv[1] == "platforms":
        build_platforms()
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
