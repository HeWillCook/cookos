# Wallpaper sources

These scripts render the 14 CookOS wallpapers (including the active Chip City preview in [../gallery/02-chip-city.webp](../gallery/02-chip-city.webp)). `s_*.py` are Blender scenes. The rest are shaders and simulations. Every image comes from code, so colors, camera and size can change.

Setup, from this folder:

```sh
uv venv --python 3.13
uv pip install bpy numpy pillow scipy moderngl numba scikit-image
```

| To | Run |
| --- | --- |
| Draft a Blender scene in seconds | `.venv/bin/python s_city.py` |
| Render it at 2880×1864 | `.venv/bin/python s_city.py 1 72` (scale, then samples) |
| Crop Chip City to 16:9 for the Grill, after the full-size render | `.venv/bin/python wide.py` |
| Render a shader piece | `.venv/bin/python finals_gl.py bh` (or `att`, `terr`, `fr`, `liq`) |
| Draw the pixel art | `.venv/bin/python pixel.py` |
| Save a scene to open in Blender | `BLEND=kitchen.blend .venv/bin/python s_kitchen.py` |

Images land in `out/`. A full-size Blender scene takes one to three minutes on an M4. The scenes use macOS system fonts, and the kitchen also needs Hack Nerd Font.
