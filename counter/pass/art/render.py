"""Close-ups of The Kitchen, the CookOS wallpaper scene, after dark, for The Pass. From a folder that has kitchen.blend and this file:

  cook grill run blender -b kitchen.blend --python render.py -- --cycles-device OPTIX

Then give them the wallpaper's own glow, from this folder:

  uv run --with numpy --with scipy --with pillow --with openexr finish.py <that folder>/out
"""
import bpy

scene = bpy.context.scene
camera, scale = scene.camera.data, scene.camera.data.ortho_scale
WIDE, SQUARE = (1200, 460), (240, 240)

# Where to look (the center and width of each crop, in pixels of the 2000 x 1294 wallpaper), and the two lights that
# replace the daylight. They are the colors the station has in the app.
SHOTS = {
    'grill': (1135, 915, 390, WIDE, '#ff5a26', '#8a2cff'),
    'kitchen': (790, 400, 430, WIDE, '#3a78ff', '#20c8ff'),
    'counter': (1050, 668, 460, WIDE, '#22dc98', '#3a6cff'),
    'sous': (815, 772, 520, WIDE, '#9a4cff', '#ff3d8a'),
    'stove': (1240, 462, 190, SQUARE, '#4f8dff', '#3a50ff'),
    'oven': (1230, 578, 170, SQUARE, '#30d0ff', '#ff6a26'),
    'pantry': (500, 510, 230, SQUARE, '#9a5cff', '#ff4a9a'),
}
lights = bpy.data.objects


def light(name, energy, color=None):
    lights[name].data.energy = energy
    if color:
        parts = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        lights[name].data.color = [((c + .055) / 1.055) ** 2.4 if c > .04045 else c / 12.92 for c in parts]


def shoot(name, shot):
    x, y, width, size, key, fill = SHOTS[shot]
    light('a.002', 620, key)
    light('a.003', 1100, fill)
    scene.render.resolution_x, scene.render.resolution_y = size
    camera.ortho_scale = scale * width / 2000
    camera.shift_x, camera.shift_y = (x - 1000) / width, (647 - y) / width
    scene.render.filepath = f'//out/{name}.exr'
    bpy.ops.render.render(write_still=True)


scene.render.resolution_percentage = 100
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value = .5
scene.cycles.samples = 160
scene.cycles.use_denoising = True
scene.render.image_settings.file_format = 'OPEN_EXR'
scene.render.image_settings.color_depth = '16'
scene.view_settings.view_transform = 'Raw'           # finish.py does the color.
for name in ('a', 'a.001', 'p', 'p.001', 'p.002'):
    light(name, 30)
light('p.003', 110)                                  # The coals light the grill from inside.
for name in SHOTS:
    shoot(name, name)

# The same grill gone cold.
for node in bpy.data.materials['fire'].node_tree.nodes:
    for plug in node.inputs:
        if 'Strength' in plug.name:
            for link in list(plug.links):
                bpy.data.materials['fire'].node_tree.links.remove(link)
            plug.default_value = 0.02
light('p.003', 0)
shoot('grill-cold', 'grill')
