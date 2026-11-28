import bpy
import math
import os
from mathutils import Vector

OUTPUT_DIR = r"c:\PlayZone\assets_3d\frames"
GLTF_PATH = r"c:\PlayZone\assets_3d\car\scene.gltf"
TOTAL_FRAMES = 48
FPS = 24

os.makedirs(OUTPUT_DIR, exist_ok=True)

# Clean empty scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Render settings (EEVEE + Transparent Background)
for engine_name in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scene.render.engine = engine_name
        break
    except Exception:
        continue

scene.render.resolution_x = 540
scene.render.resolution_y = 405
scene.render.resolution_percentage = 100
scene.render.fps = FPS
scene.frame_start = 1
scene.frame_end = TOTAL_FRAMES
scene.render.film_transparent = True
if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
    scene.eevee.taa_render_samples = 8
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = os.path.join(OUTPUT_DIR, "frame_")

# World ambient light (subtle reflections)
world = bpy.data.worlds.new("GiftWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs["Color"].default_value = (0.08, 0.09, 0.16, 1.0)
    bg.inputs["Strength"].default_value = 1.4

# Import Jaguar XJ220 glTF
bpy.ops.import_scene.gltf(filepath=GLTF_PATH)

imported_objs = list(bpy.context.scene.objects)
mesh_objs = [o for o in imported_objs if o.type == "MESH"]

# Parent root objects to CarPivot
car_pivot = bpy.data.objects.new("CarPivot", None)
scene.collection.objects.link(car_pivot)

root_objs = [o for o in imported_objs if o.parent is None]
for o in root_objs:
    o.parent = car_pivot

bpy.context.view_layer.update()

# Compute world bounding box of all meshes
min_v = Vector((1e9, 1e9, 1e9))
max_v = Vector((-1e9, -1e9, -1e9))
for m in mesh_objs:
    for corner in m.bound_box:
        wc = m.matrix_world @ Vector(corner)
        min_v.x = min(min_v.x, wc.x)
        min_v.y = min(min_v.y, wc.y)
        min_v.z = min(min_v.z, wc.z)
        max_v.x = max(max_v.x, wc.x)
        max_v.y = max(max_v.y, wc.y)
        max_v.z = max(max_v.z, wc.z)

size = max_v - min_v
center = (min_v + max_v) * 0.5
print(f"CAR_BBOX_SIZE: {size}, CENTER: {center}")

# Normalize so longest horizontal dimension is 5.8 units along Y axis
horiz_max = max(size.x, size.y, 0.001)
scale_factor = 5.8 / horiz_max

car_inner = bpy.data.objects.new("CarInner", None)
scene.collection.objects.link(car_inner)
for o in root_objs:
    o.parent = car_inner

car_inner.scale = (scale_factor, scale_factor, scale_factor)
# Align longer axis with Y
if size.x > size.y:
    car_inner.rotation_euler = (0.0, 0.0, math.radians(90.0))

bpy.context.view_layer.update()

# Recompute bounding box after scaling & rotation
min_v2 = Vector((1e9, 1e9, 1e9))
max_v2 = Vector((-1e9, -1e9, -1e9))
for m in mesh_objs:
    for corner in m.bound_box:
        wc = m.matrix_world @ Vector(corner)
        min_v2.x = min(min_v2.x, wc.x)
        min_v2.y = min(min_v2.y, wc.y)
        min_v2.z = min(min_v2.z, wc.z)
        max_v2.x = max(max_v2.x, wc.x)
        max_v2.y = max(max_v2.y, wc.y)
        max_v2.z = max(max_v2.z, wc.z)

c2 = (min_v2 + max_v2) * 0.5
car_inner.location = (-c2.x, -c2.y, -min_v2.z)
car_inner.parent = car_pivot
bpy.context.view_layer.update()

# Helper to create glowing emission materials
def make_emission_mat(name, color, strength=6.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    em = nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*color, 1.0)
    em.inputs["Strength"].default_value = strength
    mat.node_tree.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat

def make_road_mat():
    mat = bpy.data.materials.new("NeonRoadMat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.012, 0.014, 0.032, 1.0)
        bsdf.inputs["Metallic"].default_value = 0.78
        bsdf.inputs["Roughness"].default_value = 0.14
    return mat

# Create Road Slab (along Y axis)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, -0.06))
road = bpy.context.active_object
road.name = "NeonRoad"
road.scale = (2.6, 20.0, 0.12)
road.data.materials.append(make_road_mat())

# Neon Side Rails (Cyan + Purple)
cyan_mat = make_emission_mat("CyanNeon", (0.0, 0.88, 1.0), 9.0)
purple_mat = make_emission_mat("PurpleNeon", (0.72, 0.22, 1.0), 9.0)
gold_mat = make_emission_mat("GoldDash", (1.0, 0.85, 0.25), 6.5)

for side, mat in [(-1.26, cyan_mat), (1.26, purple_mat)]:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(side, 0.0, 0.015))
    rail = bpy.context.active_object
    rail.scale = (0.06, 20.0, 0.03)
    rail.data.materials.append(mat)

# Moving Center Dashed Lane Lines
dashes = []
for i in range(-7, 8):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, i * 1.4, 0.008))
    d = bpy.context.active_object
    d.scale = (0.07, 0.6, 0.016)
    d.data.materials.append(gold_mat)
    dashes.append((d, i * 1.4))

for d, base_y in dashes:
    for f in range(1, TOTAL_FRAMES + 1):
        offset = ((f - 1) * 0.55) % 1.4
        d.location.y = base_y + offset  # scroll toward -Y/+Y opposite car direction
        d.keyframe_insert(data_path="location", index=1, frame=f)

# Car headlights (attached to CarPivot, facing -Y front of car)
for hx in (-0.36, 0.36):
    spot_data = bpy.data.lights.new(name=f"Headlight_{hx}", type="SPOT")
    spot_data.energy = 320.0
    spot_data.color = (0.85, 0.96, 1.0)
    spot_data.spot_size = math.radians(52.0)
    spot_data.spot_blend = 0.88
    spot_obj = bpy.data.objects.new(name=f"Headlight_{hx}", object_data=spot_data)
    scene.collection.objects.link(spot_obj)
    spot_obj.parent = car_pivot
    spot_obj.location = (hx, -1.05, 0.26)
    spot_obj.rotation_euler = (math.radians(-78.0), 0.0, 0.0)

# Animate CarPivot: Car faces -Y (towards camera!), speeds in -> Hero Drift -> Zooms past camera!
keyframes = [
    (1,  (-0.5,  8.5, 0.0), (0.0, 0.0, math.radians(-14))),
    (14, ( 0.18, 0.5, 0.0), (0.0, 0.0, math.radians(10))),
    (22, ( 0.0,  0.0, 0.01), (0.0, 0.0, math.radians(4))),
    (34, (-0.08,-0.3, 0.0), (0.0, 0.0, math.radians(-3))),
    (48, ( 0.5, -9.5, 0.0), (0.0, 0.0, math.radians(8))),
]

for frame, loc, rot in keyframes:
    car_pivot.location = loc
    car_pivot.rotation_euler = rot
    car_pivot.keyframe_insert(data_path="location", frame=frame)
    car_pivot.keyframe_insert(data_path="rotation_euler", frame=frame)

# Default keyframe interpolation is smooth Bezier in Blender 5.x

# Studio 3-Point + Neon Rim Lighting
def add_area_light(name, loc, rot_deg, energy, size_val, color=(1.0, 1.0, 1.0)):
    ldata = bpy.data.lights.new(name=name, type="AREA")
    ldata.energy = energy
    ldata.size = size_val
    ldata.color = color
    lobj = bpy.data.objects.new(name=name, object_data=ldata)
    scene.collection.objects.link(lobj)
    lobj.location = loc
    lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    return lobj

add_area_light("KeyLight",    ( 4.5,  3.5, 5.5), (45, 0, 130), 650, 5.0, (1.0, 0.98, 0.95))
add_area_light("FillCyan",    (-5.0,  2.0, 2.5), (65, 0, -110), 420, 4.0, (0.35, 0.85, 1.0))
add_area_light("RimPurple",   (-2.0, -5.5, 3.0), (65, 0, -20), 500, 4.0, (0.8, 0.4, 1.0))
add_area_light("TopSoftbox",  ( 0.0,  0.0, 6.5), (0,  0,  0),  450, 6.0, (1.0, 1.0, 1.0))

# Camera setup (Dynamic heroic 3/4 front-side angle)
cam_data = bpy.data.cameras.new("GiftCam")
cam_data.lens = 38.0
cam_obj = bpy.data.objects.new("GiftCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Track target at center
target = bpy.data.objects.new("CamTarget", None)
target.location = (0.0, -0.1, 0.35)
scene.collection.objects.link(target)

track = cam_obj.constraints.new(type="TRACK_TO")
track.target = target
track.track_axis = "TRACK_NEGATIVE_Z"
track.up_axis = "UP_Y"

cam_keys = [
    (1,  (2.7, -3.2, 1.05)),
    (22, (2.3, -2.5, 0.88)),
    (36, (2.5, -2.1, 0.95)),
    (48, (2.9, -2.8, 1.10)),
]
for f, loc in cam_keys:
    cam_obj.location = loc
    cam_obj.keyframe_insert(data_path="location", frame=f)

print("READY_TO_RENDER")
if os.environ.get("TEST_FRAME"):
    tf = int(os.environ["TEST_FRAME"])
    scene.frame_start = tf
    scene.frame_end = tf
bpy.ops.render.render(animation=True)
print("RENDER_COMPLETE")
