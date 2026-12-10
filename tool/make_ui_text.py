"""Cuts lettering out of the level-select mockup, for use as UI text.

    python tool/make_ui_text.py <mockup.png> [preview folder] [long-con card.png]

Each word or line is cropped and keyed onto transparency (light text from a
dark background, or dark text from the gold button), then saved to
assets/images/ui/ with a manifest mapping the text to its image.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

SRC = sys.argv[1]
PREVIEW = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] != '-' else None
EXTRA = sys.argv[3] if len(sys.argv) > 3 else None
OUT = os.path.join('assets', 'images', 'ui')
os.makedirs(OUT, exist_ok=True)

# text -> (box on the mockup, 'light' text on dark or 'dark' text on gold)
CROPS = {
    'THE CLIMB': ((138, 18, 335, 108), 'light'),
    'FROM THE KINGDOM\nTO THE DEPTHS.': ((112, 121, 352, 176), 'light'),
    'TRUST ISSUES': ((614, 44, 815, 84), 'light'),
    'BETRAYAL BOULEVARD': ((614, 158, 893, 199), 'light'),
    'NOW YOU SEE ME': ((614, 271, 835, 311), 'light'),
    'SPIN DOCTOR': ((614, 384, 788, 424), 'light'),
    'COMING SOON': ((614, 425, 760, 452), 'light'),
    '01': ((505, 50, 560, 118), 'light'),
    '02': ((505, 164, 560, 231), 'light'),
    '03': ((505, 277, 560, 344), 'light'),
    '04': ((505, 391, 560, 457), 'light'),
    'TRAP JOURNAL': ((176, 364, 354, 408), 'light'),
    'CONTINUE': ((192, 452, 341, 503), 'dark'),
}

# The separate "05 THE LONG CON" card: its card is ~2.95x the mockup's.
EXTRA_CROPS = {
    'THE LONG CON': ((385, 240, 870, 350), 'light'),
    '05': ((125, 280, 270, 420), 'light'),
}
EXTRA_SCALE = 1 / 2.95

jobs = [(t, b, k, SRC, 1.0) for t, (b, k) in CROPS.items()]
if EXTRA:
    jobs += [(t, b, k, EXTRA, EXTRA_SCALE) for t, (b, k) in EXTRA_CROPS.items()]
images = {}
manifest = {}
for i, (text, box, kind, path, scale) in enumerate(jobs):
    img = images.setdefault(path, np.asarray(Image.open(path).convert('RGB')).astype(np.float32))
    x0, y0, x1, y1 = box
    crop = img[y0:y1, x0:x1]
    lum = crop.mean(axis=2)
    sat = crop.max(axis=2) - crop.min(axis=2)
    if kind == 'light':
        # Background: the darkest tenth; text: the brightest tenth.
        lo, hi = np.percentile(lum, 35), np.percentile(lum, 99)
        alpha = np.clip((lum - lo) / max(1.0, hi - lo), 0, 1)
        # Coloured text (orange, blue, purple numbers) is often darker than
        # cream: count saturated pixels too.
        alpha = np.maximum(alpha, np.clip((sat - 40) / 80, 0, 1) * (lum > lo))
        rgb = crop
    else:
        # Dark text on a gold button: the darker, the more opaque.
        lo, hi = np.percentile(lum, 1), np.percentile(lum, 60)
        alpha = np.clip((hi - lum) / max(1.0, hi - lo), 0, 1)
        rgb = crop
    alpha = np.where(alpha < 0.12, 0, alpha) ** 0.8
    rgba = np.dstack([rgb, alpha * 255]).astype(np.uint8)
    im = Image.fromarray(rgba, 'RGBA')
    bbox = im.getchannel('A').point(lambda v: 255 if v > 30 else 0).getbbox()
    if bbox:
        im = im.crop(bbox)
    # Upscale 2x (the mockup is smaller than a phone screen).
    im = im.resize((max(1, round(im.width * 2 * scale)), max(1, round(im.height * 2 * scale))), Image.LANCZOS)
    name = f'text_{i:02d}.png'
    im.save(os.path.join(OUT, name))
    manifest[text] = {'file': f'assets/images/ui/{name}', 'size': [im.width, im.height]}
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
with open(os.path.join(OUT, 'text.json'), 'w') as f:
    json.dump(manifest, f, indent=1)

if PREVIEW:
    tiles = [Image.open(os.path.join(OUT, v['file'].split('/')[-1])) for v in manifest.values()]
    W = max(t.width for t in tiles) + 40
    H = sum(t.height + 16 for t in tiles) + 20
    sheet = Image.new('RGBA', (W, H), (70, 60, 90, 255))
    y = 10
    for t in tiles:
        sheet.alpha_composite(t, (20, y))
        y += t.height + 16
    sheet.convert('RGB').save(os.path.join(PREVIEW, 'ui_text_preview.png'))
print(f'{len(manifest)} text images written')
