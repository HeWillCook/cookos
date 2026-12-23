"""Render pass.blend twice, with the heat lamps on and off. The app fades between them. See scene.py."""
import sys
import bpy

scene, draft = bpy.context.scene, 'draft' in sys.argv
scene.render.engine = 'CYCLES'
scene.cycles.device = 'GPU'
scene.cycles.samples = 40 if draft else 220
scene.cycles.use_denoising = True
scene.cycles.max_bounces, scene.cycles.sample_clamp_indirect = 8, 8
scene.cycles.caustics_reflective = scene.cycles.caustics_refractive = False
scene.render.resolution_x, scene.render.resolution_y = 3520, 1520
scene.render.resolution_percentage = 50 if draft else 100
scene.render.image_settings.file_format = 'OPEN_EXR'
scene.render.image_settings.color_depth = '16'
scene.view_settings.view_transform = 'Raw'           # finish.py does the color.


def shoot(name):
    scene.render.filepath = f'//out/{name}.exr'
    bpy.ops.render.render(write_still=True)


shoot('pass')
for lamp in bpy.data.lights:
    if lamp.type in ('SPOT', 'POINT'):
        lamp.energy = 0
for node in bpy.data.materials['bulb'].node_tree.nodes:
    if 'Emission Strength' in node.inputs:
        node.inputs['Emission Strength'].default_value = .15
shoot('pass-idle')
