"""Grade the raw pictures from render.py and shoot.py the way the wallpaper was graded, and save them here as JPEGs."""
import ast, os, sys
from pathlib import Path

import numpy as np
import OpenEXR
from PIL import Image
from scipy.ndimage import gaussian_filter

HERE = Path(__file__).resolve().parent
RAW = Path(sys.argv[1]).resolve()
os.chdir(RAW)                       # grade.py makes its own folders wherever it is imported.
sys.path.insert(0, str(HERE.parents[2] / 'brand/wallpapers/src'))
from grade import grade

# How wide each crop is, read from render.py without needing Blender.
shots = next(node.value for node in ast.parse((HERE / 'render.py').read_text()).body
             if isinstance(node, ast.Assign) and getattr(node.targets[0], 'id', '') == 'SHOTS')
widths = {key.value: shot.elts[2].value for key, shot in zip(shots.keys, shots.values)}

for file in sorted(RAW.glob('*.exr')):
    whole = file.stem.startswith('pass')          # The backdrop is its own picture, not a crop of the wallpaper.
    width = 2000 if whole else widths[file.stem.replace('-cold', '')]
    raw = OpenEXR.File(str(file)).channels()
    pixels = (raw.get('RGB') or raw['RGBA']).pixels
    if whole:
        # The racks step back, more so further right, so the tickets keep the eye. Sous stays as it is.
        pixels, scale = np.array(pixels, np.float32)[..., :3], pixels.shape[1] / 1760
        down, across = np.mgrid[0:pixels.shape[0], 0:pixels.shape[1]].astype(np.float32) / scale
        dim = np.interp(across, [1000, 1040, 1140, 1180, 1280, 1330, 1760], [1, .8, .8, 1, 1, .68, .5])
        rows = np.interp(down, [178, 186, 440, 470], [0, 1, 1, 0])
        pixels *= (1 - rows * (1 - dim))[..., None]
    if file.stem == 'pass':
        # The beams of the heat lamps in the kitchen's thin smoke. They are where scene.py hangs the lamps.
        fall = ((down - 238) / 270).clip(0, 1)
        beam = np.zeros_like(down)
        for i in range(10):
            middle = 880 + (90 + i * 192 - 880) * 22 / 22.95
            beam += (.55 if i == 6 else 1) * np.exp(-(np.abs(across - middle) / (20 + 88 * fall)) ** 4)
        beam *= (1 - fall) ** 1.3 * ((down - 236) / 6).clip(0, 1) * (down < 508)
        pixels += beam[..., None] * np.array([.34, .125, .03], np.float32)
    # Glow spreads as far as it does in the wallpaper. Its darkened edges are left out.
    image = grade(pixels, HERE / f'{file.stem}.jpg', exposure=1.15, bloom=.09 if whole else .06, vig=0, top=0, radius=2000 / width, grain=0)
    image.save(HERE / f'{file.stem}.jpg', quality=84)
    print(file.stem, image.size)

    if file.stem == 'pass':
        # The wet floor under the stations: the kitchen upside down, smeared by the water.
        up = np.asarray(image.resize((880, 380)), np.float32)[:290][::-1]
        smear = gaussian_filter(up, (34, 9, 0), mode='nearest')
        smear = smear.clip(0, 255) / 255
        gray = smear.mean(2, keepdims=True)
        smear = (gray + (smear - gray) * 1.5).clip(0, 1) * .62
        Image.fromarray((smear * 255).astype(np.uint8)).resize((1760, 1400), Image.BICUBIC).save(HERE / 'floor.jpg', quality=84)
