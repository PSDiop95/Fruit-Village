"""Icônes 3D du menu principal (Fruit Village), modélisées et rendues dans Blender.

Style : cartoon low-poly lissé, toon shading 3 tons + contour encre (comme le jeu).
Rendu EEVEE, fond transparent, PNG carrés dans assets/ui/icons/.

  blender -b -P tools/blender/menu_icons.py -- <dossier_sortie> [taille_px]
"""
import math
import os
import sys

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(ARGS[0] if ARGS else "assets/ui/icons")
SIZE = int(ARGS[1]) if len(ARGS) > 1 else 320
INK = (0.17, 0.09, 0.05)


def hexcol(h):
    h = h.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # sRGB -> linéaire (les couleurs du jeu sont données en sRGB)
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


# ---------------------------------------------------------------- Scène

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = SIZE
    sc.render.resolution_y = SIZE
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    try:
        sc.view_settings.view_transform = "Standard"
        sc.view_settings.look = "None"
    except TypeError:
        pass
    world = bpy.data.worlds.new("W")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (1, 0.96, 0.9, 1)
    bg.inputs[1].default_value = 0.55
    return sc


_mats = {}


def toon(name, color):
    """Diffuse -> Shader to RGB -> rampe à 3 paliers -> émission."""
    if name in _mats:
        return _mats[name]
    base = hexcol(color) if isinstance(color, str) else color
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    dif.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    dark = tuple(c * 0.62 for c in base)
    light = tuple(min(c * 1.0 + 0.10, 1.0) for c in base)
    cr.elements[0].position = 0.0
    cr.elements[0].color = (*dark, 1)
    cr.elements[1].position = 0.28
    cr.elements[1].color = (*base, 1)
    e = cr.elements.new(0.82)
    e.color = (*light, 1)
    emi = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(dif.outputs[0], s2r.inputs[0])
    nt.links.new(s2r.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], emi.inputs[0])
    nt.links.new(emi.outputs[0], out.inputs[0])
    _mats[name] = m
    return m


def outline_mat():
    if "Outline" in _mats:
        return _mats["Outline"]
    m = bpy.data.materials.new("Outline")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emi = nt.nodes.new("ShaderNodeEmission")
    emi.inputs[0].default_value = (*INK, 1)
    nt.links.new(emi.outputs[0], out.inputs[0])
    m.use_backface_culling = True
    _mats["Outline"] = m
    return m


def finish(obj, mat, bevel=0.0, smooth=True, outline=0.045, segments=3):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    obj.data.materials.append(outline_mat())
    if bevel > 0:
        b = obj.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = segments
        b.limit_method = "ANGLE"
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
        try:
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
        except Exception:
            pass
    if outline > 0:
        s = obj.modifiers.new("Outline", "SOLIDIFY")
        s.thickness = outline
        s.offset = 1.0
        s.use_flip_normals = True
        s.material_offset = 1
        s.use_rim = False
    return obj


def parent_to(objs, root):
    for o in objs:
        o.parent = root


def cube(name, size, loc, mat, bevel=0.08, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, mat, bevel)


def cyl(name, r, depth, loc, mat, rot=(0, 0, 0), verts=40, bevel=0.04):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    return finish(o, mat, bevel)


def sphere(name, r, loc, mat, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, mat, 0)


def torus(name, R, r, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot,
                                     major_segments=40, minor_segments=14)
    o = bpy.context.object
    o.name = name
    return finish(o, mat, 0, outline=0.035)


def frame_camera(root, tilt=(14, 0, -22)):
    root.rotation_euler = tuple(math.radians(a) for a in tilt)
    bpy.context.view_layer.update()
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = (0, -20, 0)
    cam.rotation_euler = (math.radians(90), 0, 0)
    bpy.context.scene.camera = cam
    # Boîte englobante vue de face (X, Z).
    xs, zs = [], []
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        dg = bpy.context.evaluated_depsgraph_get()
        ev = o.evaluated_get(dg)
        for v in ev.data.vertices:
            w = ev.matrix_world @ v.co
            xs.append(w.x)
            zs.append(w.z)
    cx, cz = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2
    cam.location = (cx, -20, cz)
    cam_data.ortho_scale = max(max(xs) - min(xs), max(zs) - min(zs)) * 1.10
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 3.2
    so = bpy.data.objects.new("Sun", sun)
    bpy.context.scene.collection.objects.link(so)
    so.rotation_euler = (math.radians(55), math.radians(-35), math.radians(-30))


def render(name):
    os.makedirs(OUT, exist_ok=True)
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("ICON", name, bpy.context.scene.render.filepath)


def new_root():
    root = bpy.data.objects.new("Root", None)
    bpy.context.scene.collection.objects.link(root)
    return root


# ---------------------------------------------------------------- Icônes

def star_disc(name, r_out, r_in, points, loc, rot, depth, mat, bevel=0.0, outline=0.04, smooth=False):
    """Disque à `points` branches (étoile, engrenage) extrudé, d'un seul tenant."""
    bpy.ops.mesh.primitive_circle_add(vertices=points * 2, radius=r_out, fill_type="NGON", location=loc,
                                      rotation=rot)
    o = bpy.context.object
    o.name = name
    for i, v in enumerate(o.data.vertices):
        if i % 2:
            v.co *= r_in / r_out
    th = o.modifiers.new("Depth", "SOLIDIFY")
    th.thickness = depth
    th.offset = 0.0
    return finish(o, mat, bevel=bevel, smooth=smooth, outline=outline)


def gear_disc(name, r_root, r_tip, teeth, loc, rot, depth, mat):
    """Engrenage : profil à dents trapézoïdales, extrudé."""
    bpy.ops.mesh.primitive_circle_add(vertices=teeth * 4, radius=1, fill_type="NGON", location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    n = teeth * 4
    for i, v in enumerate(o.data.vertices):
        k = i % 4
        a = (i - 0.5 * (k in (1, 2)) + 0.5 * (k in (3,)) * 0) * math.tau / n
        r = r_tip if k in (1, 2) else r_root
        ang = i * math.tau / n + (math.tau / n * 0.35 if k == 1 else -math.tau / n * 0.35 if k == 2 else 0)
        v.co = Vector((math.cos(ang) * r, math.sin(ang) * r, 0))
    th = o.modifiers.new("Depth", "SOLIDIFY")
    th.thickness = depth
    th.offset = 0.0
    return finish(o, mat, bevel=0.05, smooth=False)


def icon_settings():
    reset()
    root = new_root()
    metal = toon("Gear", "#5FB0DE")
    hub = toon("Hub", "#FFF1CF")
    hole = toon("HoleC", "#2F6F98")
    rot = (math.radians(90), 0, 0)
    body = gear_disc("Gear", 1.0, 1.32, 8, (0, 0, 0), rot, 0.5, metal)
    ring = torus("Ring", 0.46, 0.12, (0, -0.27, 0), hub, rot=rot)
    center = cyl("Center", 0.36, 0.5, (0, -0.02, 0), hole, rot=rot)
    parent_to([body, ring, center], root)
    frame_camera(root, (12, 0, -18))
    render("settings")


def icon_missions():
    reset()
    root = new_root()
    wood = toon("Board", "#B8733A")
    paper = toon("Paper", "#FFF5DC")
    clip = toon("Clip", "#A9B4BC")
    line = toon("Line", "#D8C08E")
    check = toon("Check", "#4CB944")
    objs = [cube("Board", (1.7, 0.18, 2.2), (0, 0.1, 0), wood, 0.12),
            cube("Paper", (1.42, 0.06, 1.8), (0, -0.04, -0.1), paper, 0.04),
            cube("Clip", (0.8, 0.22, 0.32), (0, -0.08, 1.06), clip, 0.08)]
    for i in range(3):
        z = 0.45 - i * 0.5
        objs.append(cube("Line%d" % i, (0.7, 0.04, 0.12), (0.22, -0.1, z), line, 0.05))
        # coche verte : deux segments
        a = cube("CkA%d" % i, (0.12, 0.06, 0.26), (-0.50, -0.12, z - 0.02), check, 0.05, rot=(0, math.radians(-45), 0))
        b = cube("CkB%d" % i, (0.12, 0.06, 0.46), (-0.32, -0.12, z + 0.06), check, 0.05, rot=(0, math.radians(30), 0))
        objs += [a, b]
    parent_to(objs, root)
    frame_camera(root, (10, 0, -16))
    render("missions")


def icon_gift():
    reset()
    root = new_root()
    box = toon("Box", "#E8483A")
    lid = toon("Lid", "#F25A4A")
    rib = toon("Ribbon", "#FFCB2E")
    objs = [cube("Box", (1.6, 1.6, 1.2), (0, 0, -0.35), box, 0.1),
            cube("Lid", (1.8, 1.8, 0.42), (0, 0, 0.42), lid, 0.1),
            cube("RibA", (0.34, 1.84, 1.66), (0, 0, -0.12), rib, 0.04),
            cube("RibB", (1.84, 0.34, 1.66), (0, 0, -0.12), rib, 0.04)]
    objs.append(torus("BowL", 0.34, 0.12, (-0.3, 0, 0.9), rib, rot=(math.radians(90), math.radians(-30), 0)))
    objs.append(torus("BowR", 0.34, 0.12, (0.3, 0, 0.9), rib, rot=(math.radians(90), math.radians(30), 0)))
    objs.append(sphere("Knot", 0.16, (0, 0, 0.72), rib))
    parent_to(objs, root)
    frame_camera(root, (16, 0, -28))
    render("gift")


def icon_trophy():
    reset()
    root = new_root()
    gold = toon("Gold", "#FFC233")
    base = toon("Base", "#8A4B22")
    star = toon("Star", "#FFF3B0")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=0.9, location=(0, 0, 0.55))
    cup = bpy.context.object
    cup.scale = (1, 1, 1.05)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.bisect(plane_co=(0, 0, 0.75), plane_no=(0, 0, 1), clear_outer=True, use_fill=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    finish(cup, gold)
    rim = torus("Rim", 0.86, 0.07, (0, 0, 0.75), gold)
    hl = torus("HandleL", 0.32, 0.08, (-0.92, 0, 0.45), gold, rot=(math.radians(90), 0, 0))
    hr = torus("HandleR", 0.32, 0.08, (0.92, 0, 0.45), gold, rot=(math.radians(90), 0, 0))
    stem = cyl("Stem", 0.16, 0.6, (0, 0, -0.55), gold)
    foot = cyl("Foot", 0.5, 0.14, (0, 0, -0.9), gold)
    plinth = cube("Plinth", (1.3, 0.9, 0.42), (0, 0, -1.18), base, 0.08)
    # étoile sur la coupe
    st = star_disc("Star", 0.36, 0.16, 5, (0, -0.9, 0.28), (math.radians(90), 0, math.radians(180)), 0.1,
                   star, outline=0.03)
    parent_to([cup, rim, hl, hr, stem, foot, plinth, st], root)
    frame_camera(root, (8, 0, -12))
    render("trophy")


def icon_album():
    reset()
    root = new_root()
    cover = toon("Cover", "#3FAE5A")
    pages = toon("Pages", "#FFF5DC")
    fruit = toon("Fruit", "#FF8A1F")
    leaf = toon("Leaf", "#2E8B3E")
    objs = [cube("Back", (1.7, 0.12, 2.1), (0, 0.22, 0), cover, 0.06),
            cube("Pages", (1.55, 0.36, 1.95), (0.04, 0.02, 0), pages, 0.03),
            cube("Front", (1.7, 0.12, 2.1), (0, -0.2, 0), cover, 0.06),
            cube("Spine", (0.22, 0.54, 2.1), (-0.8, 0.01, 0), cover, 0.08),
            sphere("Orange", 0.42, (0.08, -0.4, 0.05), fruit, scale=(1, 0.55, 1))]
    parent_to(objs, root)
    frame_camera(root, (10, 0, -24))
    render("album")


def icon_challenge():
    reset()
    root = new_root()
    body = toon("Cal", "#FFF5DC")
    top = toon("CalTop", "#E8483A")
    ring = toon("Ring", "#A9B4BC")
    star = toon("Star", "#FFC233")
    objs = [cube("Body", (1.8, 0.2, 1.7), (0, 0, -0.25), body, 0.1),
            cube("Top", (1.8, 0.24, 0.55), (0, -0.01, 0.78), top, 0.1)]
    for x in (-0.5, 0.5):
        objs.append(torus("R%s" % x, 0.16, 0.06, (x, -0.12, 1.08), ring, rot=(0, math.radians(90), 0)))
    st = star_disc("Star", 0.62, 0.27, 5, (0, -0.16, -0.3), (math.radians(90), 0, math.radians(180)), 0.14, star)
    objs.append(st)
    parent_to(objs, root)
    frame_camera(root, (10, 0, -18))
    render("challenge")


def icon_orders():
    reset()
    root = new_root()
    wood = toon("Crate", "#C98242")
    plank = toon("Plank", "#A86530")
    objs = [cube("Crate", (2.0, 1.3, 0.9), (0, 0, -0.4), wood, 0.08)]
    for z in (-0.6, -0.2):
        objs.append(cube("P%s" % z, (2.04, 1.34, 0.1), (0, 0, z), plank, 0.03))
    fruits = [("#FF8A1F", (-0.55, 0.0, 0.2), 0.42), ("#E8483A", (0.05, -0.15, 0.25), 0.44),
              ("#7BC043", (0.62, 0.05, 0.18), 0.38), ("#FFD23F", (-0.2, 0.3, 0.42), 0.36)]
    for i, (c, loc, r) in enumerate(fruits):
        objs.append(sphere("F%d" % i, r, loc, toon("F%d" % i, c)))
    parent_to(objs, root)
    frame_camera(root, (22, 0, -20))
    render("orders")


ICONS = {"settings": icon_settings, "missions": icon_missions, "gift": icon_gift, "trophy": icon_trophy,
         "album": icon_album, "challenge": icon_challenge, "orders": icon_orders}

for _name, _fn in ICONS.items():
    _mats.clear()
    _fn()
