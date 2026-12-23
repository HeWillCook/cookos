@echo off
for %%n in (%~3) do blender -b --python-exit-code 1 --python %%n.py -- %1 %2 2>&1 | findstr /C:"SHOT" /C:"Error" /C:"line "
uv run --no-project --with numpy --with scipy --with pillow --with openexr python finish.py %~3
