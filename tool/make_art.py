"""Builds the game's art assets from the asset book images.

    python tool/make_art.py <folder with the source PNGs>

The source folder must contain (as extracted from
JUMP_Character_Backdrops_and_Platform_Asset_Book.pdf):
  character_sheet.png, bg_kingdom.png, bg_blue.png, bg_depths.png,
  plat_kingdom.png, plat_blue.png, plat_depths.png

Writes into assets/images/art/:
  bg_<biome>.jpg      backdrops
  plat_<biome>.png    platform sheets with the soft haze removed
  hero.png            the hero's animation frames, background removed
  art.json            where every platform piece and hero frame is
"""
import json
import os
import sys
from collections import deque

from PIL import Image

SRC = sys.argv[1]
OUT = os.path.join('assets', 'images', 'art')
os.makedirs(OUT, exist_ok=True)

# Alpha below this is haze or background (the depths sheet has a near-opaque
# purple haze around every piece).
ALPHA_CUT = {'kingdom': 160, 'blue': 160, 'depths': 242, 'clock': 160, 'gold': 160, 'rot': 160}

# The final-level sheets (level 4 and 5) are laid out differently: smaller
# platforms count too, and their bottom row has a chain where the older ones
# have a stair. The level 4 sheet has a white background, not transparency.
MIN_PLATFORM_W = {'clock': 60, 'gold': 60, 'rot': 60}
WHITE_BACKGROUND = {'clock'}
# Sheets with no bottom row of small parts.
NO_BOTTOM_ROW = {'clock'}
NEW_BOTTOM_ROW = ['block', 'block2', 'cornerL', 'cornerR', 'vines', 'chain', 'stairL', 'stairR', 'pillar', 'banner', 'banner2']

BOTTOM_ROW = ['block', 'block2', 'cornerL', 'cornerR', 'vines', 'stairL', 'stairR', 'pillar', 'vines2', 'banner',
              'banner2', 'vines3']


def components(mask, w, h, reach=2, min_size=20):
    """Bounding boxes of connected True regions in a 2D list."""
    seen = [[False] * w for _ in range(h)]
    out = []
    for y in range(h):
        for x in range(w):
            if not mask[y][x] or seen[y][x]:
                continue
            q = deque([(x, y)])
            seen[y][x] = True
            x0 = x1 = x
            y0 = y1 = y
            n = 0
            pts = []
            while q:
                cx, cy = q.popleft()
                n += 1
                pts.append((cx, cy))
                x0, x1, y0, y1 = min(x0, cx), max(x1, cx), min(y0, cy), max(y1, cy)
                for dx in range(-reach, reach + 1):
                    for dy in range(-reach, reach + 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and mask[ny][nx] and not seen[ny][nx]:
                            seen[ny][nx] = True
                            q.append((nx, ny))
            if n >= min_size:
                out.append({'box': (x0, y0, x1 + 1, y1 + 1), 'n': n, 'pts': pts})
    return out


def platform_sheet(biome):
    im = Image.open(os.path.join(SRC, f'plat_{biome}.png')).convert('RGBA')
    if biome in WHITE_BACKGROUND:
        # Flood the white background from a corner, then make it transparent.
        from PIL import ImageDraw
        rgb = im.convert('RGB')
        ImageDraw.floodfill(rgb, (0, 0), (255, 0, 255), thresh=40)
        px_ = rgb.load()
        a_ = Image.new('L', rgb.size, 255)
        ap = a_.load()
        for yy in range(rgb.height):
            for xx in range(rgb.width):
                if px_[xx, yy] == (255, 0, 255):
                    ap[xx, yy] = 0
        im = Image.merge('RGBA', (*im.convert('RGB').split(), a_))
    cut = ALPHA_CUT[biome]
    r, g, b, a = im.split()
    a = a.point(lambda v: 255 if v >= cut else 0)
    im = Image.merge('RGBA', (r, g, b, a))
    W, H = im.size
    # Find pieces on a 4x smaller mask, so loose vines join their platform.
    S = 4
    small = a.resize((W // S, H // S), Image.BOX)
    sw, sh = small.size
    px = small.load()
    mask = [[px[x, y] > 60 for x in range(sw)] for y in range(sh)]
    parts = components(mask, sw, sh)
    full = a.load()
    platforms, bottom = [], []
    named_extra = {}
    for p in parts:
        x0, y0, x1, y1 = [v * S for v in p['box']]
        # Tighten to the real opaque pixels.
        xs = [x for x in range(x0, min(x1, W)) for y in range(y0, min(y1, H), 2) if full[x, y]]
        ys = [y for y in range(y0, min(y1, H)) for x in range(x0, min(x1, W), 2) if full[x, y]]
        if not xs or not ys:
            continue
        x0, x1, y0, y1 = min(xs), max(xs) + 1, min(ys), max(ys) + 1
        w, h = x1 - x0, y1 - y0
        cy = (y0 + y1) / 2
        if cy > 0.76 * H and biome not in NO_BOTTOM_ROW:
            bottom.append((x0, y0, w, h))
            continue
        if h > w * 1.3:
            # Tall and narrow: a pillar, not a platform.
            named_extra.setdefault('pillar', [x0, y0, w, h])
            continue
        if w < MIN_PLATFORM_W.get(biome, 150):
            continue
        # The walking surface: the first row that is at least half solid.
        surface = 0
        for yy in range(y0, y1):
            if sum(1 for xx in range(x0, x1) if full[xx, yy]) >= 0.5 * w:
                surface = yy - y0
                break
        # Where the slab itself starts and ends, a few pixels below the surface.
        row = min(y1 - 1, y0 + surface + 4)
        solid = [xx for xx in range(x0, x1) if full[xx, row]]
        left, right = (min(solid) - x0, max(solid) + 1 - x0) if solid else (0, w)
        platforms.append({'rect': [x0, y0, w, h], 'surface': surface, 'left': left, 'right': right})
    bottom.sort(key=lambda r: r[0])
    row_names = NEW_BOTTOM_ROW if biome in MIN_PLATFORM_W else BOTTOM_ROW
    named = dict(named_extra)
    for i, rect in enumerate(bottom[:len(row_names)]):
        named[row_names[i]] = list(rect)
    if bottom and len(bottom) != len(row_names):
        print(f'  warning: {biome} bottom row has {len(bottom)} pieces, expected {len(row_names)}')
    platforms.sort(key=lambda p: p['right'] - p['left'])
    im.save(os.path.join(OUT, f'plat_{biome}.png'), optimize=True)
    print(f'{biome}: {len(platforms)} platforms, parts {sorted(named)}')
    return {'sheet': f'assets/images/art/plat_{biome}.png', 'platforms': platforms, 'parts': named}


def backdrop(biome):
    im = Image.open(os.path.join(SRC, f'bg_{biome}.png')).convert('RGB')
    path = os.path.join(OUT, f'bg_{biome}.jpg')
    im.save(path, quality=90, optimize=True)
    return {'backdrop': f'assets/images/art/bg_{biome}.jpg', 'backdropSize': list(im.size)}


# Hero frames: (name, approximate box on the character sheet).
HERO_FRAMES = {
    'idle0': (987, 153, 1065, 294), 'idle1': (1125, 156, 1203, 294),
    'idle2': (1257, 153, 1338, 294), 'idle3': (1386, 153, 1470, 294),
    'walk0': (156, 387, 240, 504), 'walk1': (312, 387, 399, 504),
    'walk2': (468, 387, 555, 504), 'walk3': (624, 390, 711, 504),
    'charge': (66, 666, 165, 741), 'jump': (228, 612, 306, 717), 'apex': (357, 567, 438, 660),
    'fall': (465, 612, 543, 714), 'land': (603, 654, 678, 741), 'crouch': (783, 651, 879, 732),
    'fallLong': (924, 888, 1008, 957), 'getUp': (1212, 879, 1314, 960), 'victory': (1365, 840, 1473, 957),
    'death': (1041, 915, 1173, 960), 'hit': (768, 882, 864, 963),
}


def is_background(c):
    r, g, b = c[:3]
    avg = (r + g + b) / 3
    sat = max(r, g, b) - min(r, g, b)
    return avg > 222 or (avg > 140 and sat < 28)


def hero():
    sheet = Image.open(os.path.join(SRC, 'character_sheet.png')).convert('RGBA')
    pad = 12
    frames = []
    for name, (x0, y0, x1, y1) in HERO_FRAMES.items():
        crop = sheet.crop((x0 - pad, y0 - pad, x1 + pad, y1 + 4))
        w, h = crop.size
        px = crop.load()
        keep = [[not is_background(px[x, y]) for x in range(w)] for y in range(h)]
        # Keep the figure (pieces that touch the detected box), drop stray
        # motion lines, arrows and text.
        comps = components(keep, w, h, reach=1, min_size=1)
        inner = (pad, pad, w - pad, h - 4)
        good = set()
        biggest = max(c['n'] for c in comps)
        for c in comps:
            bx0, by0, bx1, by1 = c['box']
            touches = bx1 > inner[0] and bx0 < inner[2] and by1 > inner[1] and by0 < inner[3]
            if touches and c['n'] >= 0.02 * biggest:
                good.update(c['pts'])
        out = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        op = out.load()
        for (x, y) in good:
            op[x, y] = px[x, y]
        bbox = out.getbbox()
        out = out.crop(bbox)
        frames.append((name, out))
    # Pack in one row.
    gap = 4
    total = sum(f.width for _, f in frames) + gap * len(frames)
    height = max(f.height for _, f in frames)
    atlas = Image.new('RGBA', (total, height), (0, 0, 0, 0))
    meta = {}
    x = 0
    for name, f in frames:
        atlas.paste(f, (x, 0))
        fp = f.load()
        # Anchor: bottom centre of the feet (the lowest quarter of the figure).
        rows = range(int(f.height * 0.75), f.height)
        cols = [xx for yy in rows for xx in range(f.width) if fp[xx, yy][3] > 0]
        ax = (min(cols) + max(cols)) / 2 if cols else f.width / 2
        meta[name] = {'rect': [x, 0, f.width, f.height], 'anchor': [round(ax, 1), f.height]}
        x += f.width + gap
    atlas.save(os.path.join(OUT, 'hero.png'), optimize=True)
    print(f'hero: {len(frames)} frames, atlas {atlas.size}')
    return {'atlas': 'assets/images/art/hero.png', 'frames': meta}


def cleaned(name, cut=160):
    im = Image.open(os.path.join(SRC, name)).convert('RGBA')
    r, g, b, a = im.split()
    a = a.point(lambda v: 255 if v >= cut else 0)
    im = Image.merge('RGBA', (r, g, b, a))
    return im.crop(im.getbbox())


def spikes():
    # A strip of stone spikes. One spike (with its stone below) tiles along
    # any width; the stone's top edge is where the platform surface is.
    im = cleaned('spikes.png')
    w, h = im.size
    a = im.getchannel('A').load()
    surface = 0
    for y in range(h):
        if sum(1 for x in range(w) if a[x, y]) >= 0.8 * w:
            surface = y
            break
    # Count the spikes along a row a third of the way down the cones.
    row = max(1, surface // 3)
    runs, inside = 0, False
    for x in range(w):
        if a[x, row] and not inside:
            runs += 1
        inside = bool(a[x, row])
    pitch = w / max(1, runs)
    unit = [round(pitch * (runs // 2)), round(pitch)]
    im.save(os.path.join(OUT, 'spikes.png'), optimize=True)
    print(f'spikes: {runs} cones, pitch {pitch:.0f}px, surface at {surface}px of {h}')
    return {'file': 'assets/images/art/spikes.png', 'size': [w, h], 'surface': surface, 'unit': unit}


def flag():
    # The flag and its pole, without the platform under it.
    im = cleaned('flag.png')
    w, h = im.size
    a = im.getchannel('A').load()
    top = h
    for y in range(h):
        if sum(1 for x in range(w) if a[x, y]) >= 0.45 * w:
            top = y
            break
    im = im.crop((0, 0, w, top + 2))
    im = im.crop(im.getbbox())
    w, h = im.size
    a = im.getchannel('A').load()
    # The pole: the leftmost solid run on rows below the cloth.
    centres = []
    for y in range(int(h * 0.7), int(h * 0.85)):
        xs = [x for x in range(w) if a[x, y]]
        if not xs:
            continue
        x1 = xs[0]
        while x1 + 1 < w and a[x1 + 1, y]:
            x1 += 1
        centres.append((xs[0] + x1) / 2)
    ax = sum(centres) / len(centres) if centres else w / 2
    im.save(os.path.join(OUT, 'flag.png'), optimize=True)
    print(f'flag: {w}x{h}, pole base at x={ax:.0f}')
    return {'file': 'assets/images/art/flag.png', 'size': [w, h], 'anchor': [round(ax, 1), h]}


manifest = {'biomes': {}, 'hero': hero(), 'spikes': spikes(), 'flag': flag()}
for biome in ['kingdom', 'blue', 'depths', 'clock', 'gold', 'rot']:
    manifest['biomes'][biome] = {**backdrop(biome), **platform_sheet(biome)}
with open(os.path.join(OUT, 'art.json'), 'w') as f:
    json.dump(manifest, f, indent=1)
print('wrote', os.path.join(OUT, 'art.json'))
