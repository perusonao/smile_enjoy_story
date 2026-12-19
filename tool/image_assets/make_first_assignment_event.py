#!/usr/bin/env python3
"""Dev-only: build assets/images/events/first_assignment.webp.

Usage:
  python3 tool/image_assets/make_first_assignment_event.py

The old `events/first_assignment.jpg` was a truncated JPEG that never
decoded, so the 「入社・初参画！」 notice always showed its fallback icon
(Owner instruction 2026-12-19: replace it with a usable picture in the same
style and size as the other event pictures).

No new art is drawn here. The picture is put together from two crops that
come from the same S.E.S. UI material sheet as the other event pictures:
the suited young engineer bust (`characters/engineer_midlevel.webp`, its
white background removed) standing in front of the daytime office
(`locations/office_day.webp`), i.e. "a new member's first day at work".
The result is 199x177 like `events/client_interview.webp` (all event
pictures are 177 px tall) and is saved as lossy WebP quality 80, the same
level as the other bundled WebP files.

Needs Pillow (with WebP) and numpy.
"""

import os
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

IMAGES = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'images')
OUT = os.path.join(IMAGES, 'events', 'first_assignment.webp')
WIDTH, HEIGHT = 199, 177
CHARACTER = os.path.join(IMAGES, 'characters', 'engineer_midlevel.webp')
BACKGROUND = os.path.join(IMAGES, 'locations', 'office_day.webp')
CHARACTER_SCALE = 1.22
# The crops carry a thin light frame from the source sheet; drop it.
BACKGROUND_TRIM = 2
QUALITY = 80


def cut_out(path):
    """The bust with its white background (reached from the top and the
    sides only, so the white shirt at the bottom stays) made transparent."""
    image = Image.open(path).convert('RGB')
    px = np.asarray(image).astype(int)
    h, w, _ = px.shape
    near_white = (px.min(axis=2) >= 228) & (np.ptp(px, axis=2) <= 18)
    background = np.zeros((h, w), bool)
    queue = deque([(0, x) for x in range(w)])
    queue.extend((y, 0) for y in range(h))
    queue.extend((y, w - 1) for y in range(h))
    while queue:
        y, x = queue.popleft()
        if background[y, x] or not near_white[y, x]:
            continue
        background[y, x] = True
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < h and 0 <= nx < w and not background[ny, nx]:
                queue.append((ny, nx))
    alpha = Image.fromarray(np.where(background, 0, 255).astype('uint8'))
    alpha = alpha.filter(ImageFilter.MinFilter(3))
    alpha = alpha.filter(ImageFilter.GaussianBlur(0.8))
    rgba = image.convert('RGBA')
    rgba.putalpha(alpha)
    return rgba


def build():
    t = BACKGROUND_TRIM
    back = Image.open(BACKGROUND).convert('RGB')
    back = back.crop((t, t, back.width - t, back.height - t))
    scale = HEIGHT / back.height
    back = back.resize((round(back.width * scale), HEIGHT), Image.LANCZOS)
    left = (back.width - WIDTH) // 2
    back = back.crop((left, 0, left + WIDTH, HEIGHT))
    # Slightly soft background so the person stands out at 56 px.
    back = back.filter(ImageFilter.GaussianBlur(0.6))

    person = cut_out(CHARACTER)
    person = person.resize(
        (round(person.width * CHARACTER_SCALE),
         round(person.height * CHARACTER_SCALE)),
        Image.LANCZOS,
    )
    canvas = back.convert('RGBA')
    canvas.alpha_composite(
        person, ((WIDTH - person.width) // 2, HEIGHT - person.height))
    return canvas.convert('RGB')


def main():
    image = build()
    image.save(OUT, 'WEBP', quality=QUALITY, method=6)
    print(f'{os.path.relpath(OUT)}: {image.size[0]}x{image.size[1]}, '
          f'{os.path.getsize(OUT)} bytes')


if __name__ == '__main__':
    main()
