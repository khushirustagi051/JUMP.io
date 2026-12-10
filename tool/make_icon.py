"""Builds the Android launcher icon from the team's square icon artwork.

    python tool/make_icon.py <icon.png>

Writes, under android/app/src/main/res/:
  mipmap-*/ic_launcher.png             legacy icons (whole artwork)
  mipmap-*/ic_launcher_foreground.png  adaptive foreground: the artwork
                                       inside the 72dp safe zone
  mipmap-*/ic_launcher_background.png  adaptive background: the artwork
                                       blurred and darkened
  mipmap-anydpi-v26/ic_launcher.xml    the adaptive icon
Modern launchers crop adaptive icons to circles or squircles; keeping the
artwork in the safe zone means the logo is never cut off.
"""
import os
import sys

from PIL import Image, ImageEnhance, ImageFilter

SRC = sys.argv[1]
RES = os.path.join('android', 'app', 'src', 'main', 'res')
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

art = Image.open(SRC).convert('RGBA')
side = min(art.size)
art = art.crop(((art.width - side) // 2, (art.height - side) // 2, (art.width + side) // 2, (art.height + side) // 2))

for name, k in DENSITIES.items():
    folder = os.path.join(RES, f'mipmap-{name}')
    os.makedirs(folder, exist_ok=True)
    # Legacy: 48dp, the whole artwork with slightly rounded corners.
    legacy = art.resize((round(48 * k), round(48 * k)), Image.LANCZOS)
    legacy.save(os.path.join(folder, 'ic_launcher.png'))
    # Adaptive: a 108dp canvas; the artwork fills the 72dp safe zone.
    full = round(108 * k)
    inner = round(72 * k)
    fg = Image.new('RGBA', (full, full), (0, 0, 0, 0))
    fg.alpha_composite(art.resize((inner, inner), Image.LANCZOS), ((full - inner) // 2, (full - inner) // 2))
    fg.save(os.path.join(folder, 'ic_launcher_foreground.png'))
    bg = art.resize((full, full), Image.LANCZOS).filter(ImageFilter.GaussianBlur(full / 20))
    bg = ImageEnhance.Brightness(bg).enhance(0.55)
    bg.save(os.path.join(folder, 'ic_launcher_background.png'))
    print(f'{name}: legacy {legacy.size[0]}px, adaptive {full}px')

anydpi = os.path.join(RES, 'mipmap-anydpi-v26')
os.makedirs(anydpi, exist_ok=True)
with open(os.path.join(anydpi, 'ic_launcher.xml'), 'w') as f:
    f.write('<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            '</adaptive-icon>\n')
print('wrote', anydpi)
