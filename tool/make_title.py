"""Splits the finished title-screen artwork into layers for the animated intro.

    python tool/make_title.py <title.png> [preview folder]

Writes into assets/images/art/:
  title_plate.jpg    the scene with the logo, texts and character removed
                     (painted over by inpainting)
  title_logo.png     the JUMP logo, transparent around it
  title_sub.png      "JUST UNO MORE JUMP" with its ornaments
  title_tap.png      "TAP TO BEGIN" with its ornaments
  title.json         where each layer and the character sit on the artwork
Needs opencv-python-headless and numpy.
"""
import json
import os
import sys

import cv2
import numpy as np

SRC = sys.argv[1]
PREVIEW = sys.argv[2] if len(sys.argv) > 2 else None
OUT = os.path.join('assets', 'images', 'art')

img = cv2.imread(SRC, cv2.IMREAD_COLOR)  # BGR
H, W = img.shape[:2]
b, g, r = [img[:, :, i].astype(np.int32) for i in range(3)]

# Gold and cream lettering: warm, fairly bright. The sky and far city are teal
# or grey, so warmth separates the lettering from them.
warm = ((r - b) > 40) & (r > 110) & ((r + g) > 230)

# Where each layer lives on the artwork (x0, y0, x1, y1), in source pixels.
BOXES = {
    'logo': (440, 10, 1240, 445),
    'sub': (520, 445, 1150, 500),
    'tap': (590, 655, 1085, 710),
}
CHAR = (660, 715, 760, 810)


def box_mask(box, base):
    m = np.zeros((H, W), np.uint8)
    x0, y0, x1, y1 = box
    m[y0:y1, x0:x1] = base[y0:y1, x0:x1].astype(np.uint8) * 255
    return m


lum = (r + g + b) / 3
layers = {}
remove = np.zeros((H, W), np.uint8)
for name, box in BOXES.items():
    m = box_mask(box, warm)
    # Close small gaps in the strokes, and take in the dark outline around them.
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    # Drop stray warm specks (e.g. a roof edge behind the logo): keep only
    # pieces that are big, or that sit low (the ornament line).
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m)
    keep = np.zeros_like(m)
    for i in range(1, n):
        x, y, w, h, area = stats[i]
        if name == 'logo' and x + w < 640 and y + h < 320:
            continue
        if area >= 6:
            keep[lab == i] = 255
    m = cv2.dilate(keep, np.ones((3, 3), np.uint8), iterations=1)
    # Include the lettering's dark outline in the layer.
    near = cv2.dilate(m, np.ones((5, 5), np.uint8), iterations=1)
    m = m | (near & ((lum < 80) * 255).astype(np.uint8))
    layers[name] = m
    # Paint out generously (outline and drop shadow).
    remove |= cv2.dilate(m, np.ones((7, 7), np.uint8), iterations=2)

# The character: near-black body and red cloak inside its box.
x0, y0, x1, y1 = CHAR
lum = (r + g + b) / 3
dark_or_red = (lum < 60) | ((r > 110) & (g < 90) & (b < 90))
cm = box_mask(CHAR, dark_or_red)
cm = cv2.dilate(cm, np.ones((5, 5), np.uint8), iterations=2)
remove |= cm

plate = cv2.inpaint(img, remove, 6, cv2.INPAINT_TELEA)
cv2.imwrite(os.path.join(OUT, 'title_plate.jpg'), plate, [cv2.IMWRITE_JPEG_QUALITY, 92])

meta = {'size': [W, H], 'layers': {}, 'hero': {}}
for name, m in layers.items():
    x0, y0, x1, y1 = BOXES[name]
    crop = img[y0:y1, x0:x1]
    alpha = cv2.GaussianBlur(m[y0:y1, x0:x1], (3, 3), 0)
    rgba = np.dstack([crop, alpha])
    ys, xs = np.nonzero(alpha > 8)
    tx0, tx1, ty0, ty1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    rgba = rgba[ty0:ty1, tx0:tx1]
    cv2.imwrite(os.path.join(OUT, f'title_{name}.png'), rgba)
    meta['layers'][name] = {'file': f'assets/images/art/title_{name}.png', 'at': [int(x0 + tx0), int(y0 + ty0)],
                            'size': [int(tx1 - tx0), int(ty1 - ty0)]}

# Where the character stood: bottom centre of its body pixels.
x0, y0, x1, y1 = CHAR
ys, xs = np.nonzero(box_mask(CHAR, dark_or_red)[y0:y1, x0:x1])
meta['hero'] = {'x': int(x0 + (xs.min() + xs.max()) / 2), 'y': int(y0 + ys.max() + 1), 'height': int(ys.max() - ys.min() + 1)}
meta['plate'] = 'assets/images/art/title_plate.jpg'
with open(os.path.join(OUT, 'title.json'), 'w') as f:
    json.dump(meta, f, indent=1)
print(json.dumps(meta, indent=1))

if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    cv2.imwrite(os.path.join(PREVIEW, 'title_remove_mask.png'), remove)
    cv2.imwrite(os.path.join(PREVIEW, 'title_plate_preview.jpg'), plate)
