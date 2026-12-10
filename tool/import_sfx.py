"""Turns the team's sound-effect recordings into the game's sound files.

    python tool/import_sfx.py <folder with the .mp3 files>

Needs ffmpeg (the imageio-ffmpeg package provides one). Each recording is
trimmed to its first sound, cut to length, faded out, levelled and saved as
mono WAV in assets/audio/sfx/. Run `dart run tool/make_sfx.dart` first: the
synthesised chimes stay, and its wet splat is layered under the death impact.
"""
import os
import re
import subprocess
import sys

import imageio_ffmpeg

SRC = sys.argv[1]
OUT = os.path.join('assets', 'audio', 'sfx')
FF = imageio_ffmpeg.get_ffmpeg_exe()

# name: (source file, seconds to keep, peak level in dB)
SOUNDS = {
    'jump': ('swoosh1.mp3', 0.55, -5),
    'jump_2': ('swoosh3.mp3', 0.55, -5),
    'jump_3': ('swoosh5.mp3', 0.55, -5),
    'slide': ('swoosh4.mp3', 1.1, -4),
    'land': ('ground impact.mp3', 0.6, -9),
    'heavyLand': ('dragon-studio-deep-loud-thud-sound-482868.mp3', 1.4, -2),
    'bump': ('character fall impact 1.mp3', 0.35, -10),
    'crumble': ('ground breaking.mp3', 1.6, -3),
    'rumble': ('ground rumble 1.mp3', 2.2, -2),
    'spikes': ('sword unsheath.mp3', 0.8, -4),
    'trap': ('sword swing.mp3', 0.7, -5),
    'splat': ('character fall impact 1.mp3', 1.1, -1),
}


def max_volume(path):
    out = subprocess.run([FF, '-hide_banner', '-i', path, '-af', 'volumedetect', '-f', 'null', '-'],
                         capture_output=True, text=True).stderr
    m = re.search(r'max_volume: (-?[\d.]+) dB', out)
    return float(m.group(1)) if m else 0.0


def render(name, src, keep, peak, extra_input=None):
    tmp = os.path.join(OUT, f'_{name}.wav')
    fade = min(0.25, keep * 0.4)
    chain = (f'silenceremove=start_periods=1:start_threshold=-42dB,'
             f'atrim=0:{keep},afade=t=out:st={keep - fade}:d={fade},aresample=32000')
    cmd = [FF, '-hide_banner', '-loglevel', 'error', '-y', '-i', os.path.join(SRC, src)]
    if extra_input:
        # Layer a second sound under the first (death: impact + wet splat).
        cmd += ['-i', extra_input, '-filter_complex',
                f'[0:a]{chain}[a];[1:a]volume=-7dB,aresample=32000[b];[a][b]amix=inputs=2:duration=longest:normalize=0']
    else:
        cmd += ['-af', chain]
    cmd += ['-ac', '1', tmp]
    subprocess.run(cmd, check=True)
    gain = peak - max_volume(tmp)
    dst = os.path.join(OUT, f'{name}.wav')
    subprocess.run([FF, '-hide_banner', '-loglevel', 'error', '-y', '-i', tmp, '-af', f'volume={gain}dB',
                    '-ac', '1', '-c:a', 'pcm_s16le', dst], check=True)
    os.remove(tmp)
    print(f'{name:10s} <- {src}  ({keep}s, peak {peak} dB)')


wet = os.path.join(OUT, 'splat.wav')
wet_copy = os.path.join(OUT, '_wet.wav')
if os.path.exists(wet):
    os.replace(wet, wet_copy)
for name, (src, keep, peak) in SOUNDS.items():
    render(name, src, keep, peak, extra_input=wet_copy if name == 'splat' and os.path.exists(wet_copy) else None)
if os.path.exists(wet_copy):
    os.remove(wet_copy)
