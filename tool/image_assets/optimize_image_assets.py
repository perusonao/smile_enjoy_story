#!/usr/bin/env python3
"""Dev-only: inventory and lighten the bundled UI images (assets/images/).

Usage:
  python3 tool/image_assets/optimize_image_assets.py report
  python3 tool/image_assets/optimize_image_assets.py convert-jpg

`report` prints every bundled image with its format, pixel size and bytes.

`convert-jpg` re-encodes each JPEG as a lossy WebP of the same pixel size.
For each file it picks the lowest WebP quality (80..95) whose result still
matches the JPEG as decoded today closely enough that the change cannot be
seen (luma SSIM >= 0.985 and RGB PSNR >= 38 dB), and keeps the WebP only if
it is at least 10% smaller. A JPEG that does not decode cleanly is left
alone (it is reported, not touched). The JPEG is deleted when its WebP is
written; lib/ui/asset_paths.dart must point at the new name.

Existing WebP files are not re-encoded: they are already near quality 80, so
a second lossy pass would cost quality for almost no saving.

Needs Pillow (with WebP) and numpy.
"""

import io
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'images')
MIN_SSIM = 0.985
MIN_PSNR = 38.0
MIN_SAVING = 0.10


def _gauss(n=11, sigma=1.5):
    x = np.arange(n) - n // 2
    g = np.exp(-(x ** 2) / (2 * sigma * sigma))
    return g / g.sum()


_G = _gauss()


def _blur(a):
    a = np.apply_along_axis(lambda r: np.convolve(r, _G, 'valid'), 1, a)
    return np.apply_along_axis(lambda c: np.convolve(c, _G, 'valid'), 0, a)


def ssim(a, b):
    """Mean SSIM of two greyscale images (Gaussian 11x11, sigma 1.5)."""
    x = np.asarray(a, dtype=np.float64)
    y = np.asarray(b, dtype=np.float64)
    c1, c2 = (0.01 * 255) ** 2, (0.03 * 255) ** 2
    mx, my = _blur(x), _blur(y)
    sxx = _blur(x * x) - mx * mx
    syy = _blur(y * y) - my * my
    sxy = _blur(x * y) - mx * my
    m = ((2 * mx * my + c1) * (2 * sxy + c2)) / (
        (mx * mx + my * my + c1) * (sxx + syy + c2))
    return float(m.mean())


def psnr(a, b):
    x = np.asarray(a, dtype=np.float64)
    y = np.asarray(b, dtype=np.float64)
    mse = ((x - y) ** 2).mean()
    return 99.0 if mse == 0 else float(10 * np.log10(255 ** 2 / mse))


def images():
    for d, _, files in sorted(os.walk(ROOT)):
        for f in sorted(files):
            if f.lower().endswith(('.jpg', '.jpeg', '.png', '.webp')):
                yield os.path.join(d, f)


def rel(p):
    return os.path.relpath(p, os.path.join(ROOT, '..', '..'))


def report():
    total = 0
    for p in images():
        size = os.path.getsize(p)
        total += size
        try:
            im = Image.open(p)
            im.load()
            info = f'{im.format}\t{im.width}x{im.height}'
        except OSError as e:
            info = f'BROKEN ({e})'
        print(f'{rel(p)}\t{info}\t{size}')
    print(f'TOTAL\t\t\t{total}')


def webp_bytes(im, quality):
    buf = io.BytesIO()
    im.save(buf, 'WEBP', quality=quality, method=6)
    return buf.getvalue()


def convert_jpg():
    for p in images():
        if not p.lower().endswith(('.jpg', '.jpeg')):
            continue
        before = os.path.getsize(p)
        try:
            src = Image.open(p)
            src.load()
        except OSError as e:
            print(f'SKIP {rel(p)}: does not decode ({e})')
            continue
        ref = src.convert('RGB')
        ref_luma = ref.convert('L')
        chosen = None
        for q in range(80, 96):
            data = webp_bytes(ref, q)
            out = Image.open(io.BytesIO(data)).convert('RGB')
            s = ssim(ref_luma, out.convert('L'))
            p_ = psnr(ref, out)
            if s >= MIN_SSIM and p_ >= MIN_PSNR:
                chosen = (q, data, s, p_)
                break
        if chosen is None:
            print(f'KEEP {rel(p)}: no quality meets the bar')
            continue
        q, data, s, p_ = chosen
        if len(data) > before * (1 - MIN_SAVING):
            print(f'KEEP {rel(p)}: WebP q{q} saves under 10%')
            continue
        target = os.path.splitext(p)[0] + '.webp'
        with open(target, 'wb') as f:
            f.write(data)
        os.remove(p)
        print(f'WEBP {rel(p)} -> {os.path.basename(target)} q{q} '
              f'{before} -> {len(data)} bytes (SSIM {s:.4f}, PSNR {p_:.1f} dB)')


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'report'
    {'report': report, 'convert-jpg': convert_jpg}[cmd]()
