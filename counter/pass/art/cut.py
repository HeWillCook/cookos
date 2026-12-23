"""Cut the pictures The Pass uses out of the two renders. From this folder: uv run --with pillow cut.py <folder with parts.jpg and metal.jpg>

The renders come from brand/design-review/dashboard/src, on the Grill:
  cook grill run --name "Dashboard metal sheet, full quality" run.bat 2 160 metal
  cook grill run --name "Dashboard chips and screws, full quality" run.bat 8 120 parts
"""
import sys
from pathlib import Path
from PIL import Image, ImageEnhance

made, here = Path(sys.argv[1]), Path(__file__).parent
parts = Image.open(made / 'parts.jpg')
k = parts.width / 620                       # Pixels for each point of the scene.
for i, (name, light) in enumerate((('grill', 1), ('grill-off', .8), ('kitchen', .8), ('kitchen-off', .8), ('counter', .78))):
    x = 4 + 104 * i
    chip = parts.crop([round(v * k) for v in (x + 2, 14, x + 94, 106)])
    if name == 'grill':
        chip.save(here / 'icon.jpg', quality=90)
    ImageEnhance.Brightness(chip.resize((368, 368), Image.LANCZOS)).enhance(light).save(here / f'{name}.jpg', quality=90)
for i in range(4):
    x, y = 548 + i % 2 * 48, 36 + i // 2 * 48
    parts.crop([round(v * k) for v in (x - 5, y - 5, x + 5, y + 5)]).resize((40, 40), Image.LANCZOS).save(here / f'screw-{i}.jpg', quality=92)
Image.open(made / 'metal.jpg').save(here / 'metal.jpg', quality=88)
