"""Renders a model the way each sheet view sees it and shows where the two disagree. It only measures: one silhouette
per view against the sheet's, and inside the outline the model's edges against the sheet's creases; nothing per part
and no reading of what a difference means.
Input is a sheet_read.py output folder and a model (.glb, .gltf, .fbx, .obj, .blend). Each compared view is named with
the model axes it shows: --view side=+y,+z means image-right is the model's +Y and image-up its +Z, in Blender's world
axes after import (a glTF's Y-up becomes Z-up); the same pairs can come from --axes, a json {"side": ["+y", "+z"]}.
With --view only the named views are compared (--view side alone takes its axes from --axes); with --axes alone, every
view in the file.
The sheet's silhouette is its colour edge, the line where the anti-aliased rim is half object: the edge trace.py puts
its outlines on (its view_edge), not sheet_read.py's mask, which takes in the whole rim. A view's box and every known
size are that silhouette's.
The model is rendered by a background Blender (this file runs itself inside it), orthographic, at the sheet's
resolution, in a scene of its own that is never saved. A .blend is rendered as it stands: its visible meshes, or
--collection's, or --objects and their children, at --frame. --live renders --objects of the open Blender through the
bridge (modeler/tools/bl.py) instead, and removes its scene and camera afterwards.
One scale serves every compared view: --known, else trace.json's scale for the first compared view, else sheet.json's,
else fitted so the model's longer side fills the first view's box. The raw placement centres the model's bounding box
across the silhouette's and stands its lowest point on the silhouette's lowest. The fit then finds one scale ratio for all
views and a half-pixel shift per view that give the highest mean IoU, rotation fixed, and turns them into what the
model needs: a scale ratio and an offset in studs along its own axes. The mismatch at the raw placement, less the
mismatch left after the fit, is what scale and position cost; what is left is shape.
--apply scales and moves the model by the fit: a file is written as a corrected copy <name>_fitted.<ext> in --out,
the original untouched; with --live the named objects are changed in the open scene, which is not saved. The corrected
model is rendered through the first round's cameras and measured as a second round.
Writes into --out (by default <sheet_read folder>/compare): compare.json (scale, fit, per view the raw and fitted IoU,
the pixels only the sheet or only the model has, and every earlier run's numbers), compare.png (per view the sheet, the
raw overlay and the fitted overlay: red = the sheet has it and the model doesn't, blue = the model has it and the sheet
doesn't, the trace.py outline as a thin yellow line, and the edge per row), views/<view>/model.png, overlay_raw.png,
overlay_fit.png and rows.png (applied_ in front for the --apply round), and progress.png, which gains one row per round.
The edge per row, at the fitted placement: for every pixel row both silhouettes reach, how far the sheet's outermost
left and right pixel lie outside the model's (positive, red: the sheet is wider there; negative, blue: the model is),
drawn ROW_GAIN (12) times larger so a one-pixel error shows. compare.json's rows.runs lists the largest stretches of
ROW_RUN (3) or more rows off the same way by ROW_MIN (1) px or more, with where they are along the view's up axis in
model studs; the console prints them.
The look inside the outline (every run, --no-look skips it), per view, at a whole multiple of the sheet's pixels:
look_colour.png, the model through the view's camera with its own materials, or with --maps <..._Color.png> (and the
_Roughness, _Metalness and _Normal files beside it) on a geometry-only model, under an even white world and one soft
sun; look_grey.png and look_grey_34.png, the model plain grey under studio light from the view and turned to a 3/4
angle; look_edges.png, the edge match. Model edges are the mesh edges marked sharp, open, or between faces over
--edge-angle (30 degrees), where the view's camera sees them (vertices at one place are welded first, so a file's
split seams don't count); those on the model's own outline are left out. Sheet creases are trace.json's ridges and
valleys. Two numbers, at the fitted placement: the share of crease length with a model edge within --edge-reach (4 px),
and the share of model edge length with a crease that near. look.png puts the five beside each other per view, and the
numbers go into compare.json and each progress.png row. Lines where two parts pass through each other are not mesh
edges and are not counted.

/opt/homebrew/anaconda3/bin/python3 modeler/tools/compare.py <sheet_read folder> <model> --view <view>=<right>,<up>
    [--view ...] [--axes <json>] [--trace <trace folder>] [--out <dir>] [--known <view>:<height|width>=<studs>]
    [--objects <name>,<name>] [--collection <name>] [--frame <n>] [--apply] [--label <text>] [--blender <path>]
    [--no-look] [--maps <Color.png>] [--edge-angle <degrees>] [--edge-reach <px>]
/opt/homebrew/anaconda3/bin/python3 modeler/tools/compare.py <sheet_read folder> --live --objects <name>,<name>
    --view <view>=<right>,<up> [--apply] [--bridge <bl.py>] [...]
"""
import argparse
import datetime
import json
import math
import os
import subprocess
import sys

try:
    import bmesh
    import bpy
    from mathutils import Matrix, Vector
    from mathutils.bvhtree import BVHTree
except ImportError:
    bpy = None

if bpy is None:
    import importlib.util

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import render_lock

    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    from scipy import ndimage as ndi
    from scipy import signal, spatial

BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"
AXES = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}
BRIDGE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bl.py")
MIN_PAD = 16
FIT_RANGE = 2.0
FIT_COARSE = 1.02
FIT_FINE = 0.001
FIT_FINE_STEPS = 20
FIT_GAIN = 1e-6
FIT_PARTS = [(0.0, 0.0), (0.5, 0.0), (0.0, 0.5), (0.5, 0.5)]
ALPHA_SOLID = 128
EDGE_SAMPLES = 8
LOOK_LONG = 3600
LOOK_ZOOM_MAX = 4
LOOK_TURN = 40.0
LOOK_TILT = 25.0
LOOK_GREY = (0.8, 0.8, 0.8)
LOOK_WORLD = 0.6
LOOK_SUN = 1.5
LOOK_BACK = (58, 60, 66)
LOOK_DIM = 0.45
FEATURE_ANGLE = 30.0
FEATURE_REACH = 4.0
FEATURE_STEP = 0.5
FEATURE_LIFT = 0.05
FEATURE_INSET = 1.5
FEATURE_WELD = 1e-5
CREASE_MATCHED = (60, 255, 60)
CREASE_ALONE = (255, 50, 50)
MODEL_MATCHED = (0, 220, 255)
MODEL_ALONE = (255, 160, 0)
MODEL_RIM = (120, 120, 132)
SHEET_ONLY = (235, 30, 30)
MODEL_ONLY = (40, 90, 255)
OUTLINE = (255, 230, 0)
ROW_GAIN = 12
ROW_COLUMN = 84
ROW_MIN = 1
ROW_RUN = 3
ROW_LIST = 10
TINT = 0.78
AGREE_FADE = 0.35
PANEL = (16, 18, 24)
TEXT = (235, 235, 240)
DIM = (150, 155, 165)
GAP = 14
HEADER = 64
CAPTION = 62
STRIP_HEIGHT = 420
STRIP_LABEL = 26
STRIP_CAPTION = 54
FONTS = ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc",
         "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]


def blender_selection(job):
    path = job["model"]
    kind = os.path.splitext(path)[1].lower() if path else ".blend"
    if kind != ".blend":
        bpy.ops.wm.read_factory_settings(use_empty=True)
    if kind in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif kind == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    elif kind == ".obj":
        bpy.ops.wm.obj_import(filepath=path)
    elif kind != ".blend":
        raise RuntimeError("compare: cannot read a %s model" % kind)
    if job["objects"]:
        missing = [name for name in job["objects"] if name not in bpy.data.objects]
        if missing:
            raise RuntimeError("compare: no object named %s" % ", ".join(missing))
        named = [bpy.data.objects[name] for name in job["objects"]]
        roots = [o for o in named if not any(o in other.children_recursive for other in named)]
        family = {o for root in roots for o in [root, *root.children_recursive]}
        return [o for o in family if o.type == "MESH" and not o.hide_render], roots
    if job["collection"]:
        collection = bpy.data.collections.get(job["collection"])
        if not collection:
            raise RuntimeError("compare: no collection '%s' (has: %s)" % (job["collection"], ", ".join(bpy.data.collections.keys())))
        meshes = [o for o in collection.all_objects if o.type == "MESH" and not o.hide_render]
    else:
        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.hide_render and o.visible_get()]
    roots = []
    for item in meshes:
        while item.parent:
            item = item.parent
        if item not in roots:
            roots.append(item)
    return meshes, roots


def blender_apply(job, roots):
    change = Matrix.Translation(Vector(job["apply"]["offset"])) @ Matrix.Scale(job["apply"]["scale"], 4)
    for root in roots:
        root.matrix_world = change @ root.matrix_world
    bpy.context.view_layer.update()
    path = job["apply"]["copy"]
    if not path:
        return
    kind = os.path.splitext(path)[1].lower()
    if kind == ".blend":
        bpy.ops.wm.save_as_mainfile(filepath=path, copy=True)
    elif kind in (".glb", ".gltf"):
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB" if kind == ".glb" else "GLTF_SEPARATE")
    elif kind == ".fbx":
        bpy.ops.export_scene.fbx(filepath=path)
    else:
        bpy.ops.wm.obj_export(filepath=path)


def blender_points(scene, objects):
    layer = scene.view_layers[0]
    layer.update()
    points = []
    for source in objects:
        evaluated = source.evaluated_get(layer.depsgraph)
        mesh = evaluated.to_mesh()
        points.extend(evaluated.matrix_world @ v.co for v in mesh.vertices)
        evaluated.to_mesh_clear()
    return points


def blender_aim(camera, points, right, up, toward, middle, span):
    depth = [p.dot(toward) for p in points]
    reach = max(depth) - min(depth) + 10
    placed = Matrix((right, up, toward)).transposed().to_4x4()
    placed.translation = right * middle[0] + up * middle[1] + toward * (max(depth) + reach)
    camera.matrix_world = placed
    camera.data.ortho_scale = span
    camera.data.clip_start = 0.001
    camera.data.clip_end = reach * 3


def blender_shot(scene, path, size):
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=scene.name)


def blender_maps(maps, made):
    material = bpy.data.materials.new("CompareMaps")
    made.append((bpy.data.materials, material))
    if not material.node_tree:
        material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()
    surface = tree.nodes.new("ShaderNodeBsdfPrincipled")
    tree.links.new(surface.outputs[0], tree.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    for key, socket in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic"), ("normal", "Normal")):
        if key not in maps:
            continue
        image = bpy.data.images.load(maps[key])
        made.append((bpy.data.images, image))
        texture = tree.nodes.new("ShaderNodeTexImage")
        texture.image = image
        if key != "color":
            image.colorspace_settings.name = "Non-Color"
        if key != "normal":
            tree.links.new(texture.outputs[0], surface.inputs[socket])
            continue
        bump = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(texture.outputs[0], bump.inputs["Color"])
        tree.links.new(bump.outputs[0], surface.inputs[socket])
    return material


def blender_features(scene, objects, angle):
    layer = scene.view_layers[0]
    layer.update()
    corners, faces, features = [], [], []
    for source in objects:
        evaluated = source.evaluated_get(layer.depsgraph)
        mesh = bmesh.new()
        mesh.from_mesh(evaluated.to_mesh())
        evaluated.to_mesh_clear()
        mesh.transform(evaluated.matrix_world)
        bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=FEATURE_WELD)
        mesh.normal_update()
        mesh.verts.index_update()
        first = len(corners)
        corners.extend(v.co.copy() for v in mesh.verts)
        faces.extend([first + v.index for v in face.verts] for face in mesh.faces)
        for edge in mesh.edges:
            sides = edge.link_faces
            if not sides or (len(sides) == 2 and edge.smooth and edge.calc_face_angle(0.0) < angle):
                continue
            features.append((edge.verts[0].co.copy(), edge.verts[1].co.copy(), [face.normal.copy() for face in sides]))
        mesh.free()
    return BVHTree.FromPolygons(corners, faces), features


def blender_features_seen(look, right, up, toward, middle, size, scale):
    tree, features = look["features"]
    step, lift = FEATURE_STEP / scale, toward * (FEATURE_LIFT / scale)
    runs = []
    for a, b, normals in features:
        if not any(normal.dot(toward) > 1e-6 for normal in normals):
            continue
        span = b - a
        count = max(int(math.ceil(math.hypot(span.dot(right), span.dot(up)) / step)), 1)
        run = []
        for i in range(count + 2):
            point = a.lerp(b, i / count) if i <= count else None
            if point is not None and tree.ray_cast(point + lift, toward)[0] is None:
                run.append([round(size[0] / 2 + (point.dot(right) - middle[0]) * scale, 2),
                            round(size[1] / 2 - (point.dot(up) - middle[1]) * scale, 2)])
                continue
            if len(run) > 1:
                runs.append(run)
            run = []
    return runs


def blender_look(job, scene, camera, points, look, view, axes, middle, size, scale):
    right, up, toward = axes
    zoom = job["look"]["zoom"]
    folder = os.path.join(job["out"], "views", view["name"])
    blender_shot(scene, os.path.join(folder, job["prefix"] + "look_grey.png"), (size[0] * zoom, size[1] * zoom))

    turn, tilt = math.radians(LOOK_TURN), math.radians(LOOK_TILT)
    away = toward * math.cos(turn) + right * math.sin(turn)
    away = (away * math.cos(tilt) + up * math.sin(tilt)).normalized()
    across = up.cross(away).normalized()
    above = away.cross(across)
    wide, tall = [p.dot(across) for p in points], [p.dot(above) for p in points]
    turned = (int(math.ceil((max(wide) - min(wide)) * scale)) + 2 * MIN_PAD, int(math.ceil((max(tall) - min(tall)) * scale)) + 2 * MIN_PAD)
    blender_aim(camera, points, across, above, away, [(max(wide) + min(wide)) / 2, (max(tall) + min(tall)) / 2], max(turned) / scale)
    blender_shot(scene, os.path.join(folder, job["prefix"] + "look_grey_34.png"), (turned[0] * zoom, turned[1] * zoom))

    blender_aim(camera, points, right, up, toward, middle, max(size) / scale)
    look["sun"].rotation_euler = (-(toward * 0.75 + up * 0.5 - right * 0.45)).to_track_quat("-Z", "Y").to_euler()
    scene.render.engine = look["engine"]
    scene.view_layers[0].material_override = look["material"]
    blender_shot(scene, os.path.join(folder, job["prefix"] + "look_colour.png"), (size[0] * zoom, size[1] * zoom))
    scene.view_layers[0].material_override = None
    scene.render.engine = "BLENDER_WORKBENCH"
    return blender_features_seen(look, right, up, toward, middle, size, scale)


def blender_look_start(job, scene, objects, made):
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "SINGLE"
    shading.single_color = LOOK_GREY
    shading.show_cavity = shading.show_shadows = shading.show_object_outline = False
    scene.display.render_aa = "8"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    world = bpy.data.worlds.new("CompareWorld")
    made.append((bpy.data.worlds, world))
    if not world.node_tree:
        world.use_nodes = True
    world.node_tree.nodes.clear()
    glow = world.node_tree.nodes.new("ShaderNodeBackground")
    glow.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    glow.inputs["Strength"].default_value = LOOK_WORLD
    world.node_tree.links.new(glow.outputs[0], world.node_tree.nodes.new("ShaderNodeOutputWorld").inputs[0])
    scene.world = world
    light = bpy.data.lights.new("CompareSun", "SUN")
    light.energy = LOOK_SUN
    sun = bpy.data.objects.new("CompareSun", light)
    made.extend([(bpy.data.objects, sun), (bpy.data.lights, light)])
    scene.collection.objects.link(sun)
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    return {"sun": sun, "engine": next((e for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE") if e in engines), "BLENDER_EEVEE"),
            "material": blender_maps(job["look"]["maps"], made) if job["look"]["maps"] else None,
            "features": blender_features(scene, objects, math.radians(job["look"]["angle"]))}


def blender_views(job, scene, camera, points, look):
    scale = job["px_per_stud"]
    result = {"views": []}
    for view in job["views"]:
        right, up = Vector(AXES[view["right"]]), Vector(AXES[view["up"]])
        toward = right.cross(up)
        across = [p.dot(right) for p in points]
        height = [p.dot(up) for p in points]
        extent = (max(across) - min(across), max(height) - min(height))
        if not scale:
            side = 1 if extent[1] >= extent[0] else 0
            scale = view["box"][side] / extent[side]
            result["fitted"] = {"view": view["name"], "side": ("width", "height")[side], "pixels": view["box"][side],
                                "studs": round(extent[side], 5)}
        middle = view["centre"] or [(max(across) + min(across)) / 2 - view["inset"][0] / scale,
                                    min(height) + (view["box"][1] / 2 - view["inset"][1]) / scale]
        over = max((max(across) - middle[0]) * scale - view["box"][0] / 2, (middle[0] - min(across)) * scale - view["box"][0] / 2,
                   (max(height) - middle[1]) * scale - view["box"][1] / 2, (middle[1] - min(height)) * scale - view["box"][1] / 2, 0)
        pad = int(math.ceil(over)) + MIN_PAD
        size = (view["box"][0] + 2 * pad, view["box"][1] + 2 * pad)
        blender_aim(camera, points, right, up, toward, middle, max(size) / scale)
        blender_shot(scene, os.path.join(job["out"], "views", view["name"], job["prefix"] + "model.png"), size)
        result["views"].append({"name": view["name"], "pad": pad, "size": list(size), "centre": list(middle),
                                "model_studs": [round(extent[0], 5), round(extent[1], 5)]})
        if look:
            result["views"][-1]["feature_edges"] = blender_look(job, scene, camera, points, look, view, (right, up, toward),
                                                                middle, size, scale)
    result["px_per_stud"] = scale
    return result


def blender_render(jobPath):
    with open(jobPath) as handle:
        job = json.load(handle)
    objects, roots = blender_selection(job)
    if not objects:
        raise RuntimeError("compare: the model has no visible mesh")
    if job["apply"]:
        blender_apply(job, roots)
    frame = bpy.context.scene.frame_current if job["frame"] is None else job["frame"]
    scene = bpy.data.scenes.new("Compare")
    cameraData = bpy.data.cameras.new("CompareCamera")
    camera = bpy.data.objects.new("CompareCamera", cameraData)
    made = [(bpy.data.objects, camera), (bpy.data.cameras, cameraData)]
    try:
        for item in objects:
            scene.collection.objects.link(item)
        scene.frame_set(frame)
        cameraData.type = "ORTHO"
        scene.collection.objects.link(camera)
        scene.camera = camera
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.render.film_transparent = True
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        look = blender_look_start(job, scene, objects, made) if job["look"] else None
        result = blender_views(job, scene, camera, blender_points(scene, objects), look)
    finally:
        bpy.data.scenes.remove(scene)
        for owner, block in made:
            owner.remove(block)
    result.update({"frame": frame, "objects": sorted(o.name for o in objects), "moved": sorted(o.name for o in roots)})
    with open(job["result"], "w") as handle:
        json.dump(result, handle)


def font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def axes_read(entries, path, views):
    stored = {}
    if path:
        with open(path) as handle:
            stored = {name: [a.lower() for a in pair] for name, pair in json.load(handle).items()}
    axes = {} if entries else stored
    for entry in entries or []:
        name, _, pair = entry.partition("=")
        if not pair and name not in stored:
            raise SystemExit("--view %s: give its axes, --view %s=<right>,<up>, or an --axes json that has it" % (name, name))
        axes[name] = pair.lower().split(",") if pair else stored[name]
    if not axes:
        raise SystemExit("compare: name the views to compare, e.g. --view side=+y,+z (views: %s)" % ", ".join(views))
    for name, pair in axes.items():
        if name not in views:
            raise SystemExit("--view %s: no such view (views: %s)" % (name, ", ".join(views)))
        if len(pair) != 2 or any(a not in AXES for a in pair) or pair[0][1] == pair[1][1]:
            raise SystemExit("--view %s: expected <right>,<up> as two different axes out of %s" % (name, " ".join(AXES)))
    return axes


def trace_tools():
    spec = importlib.util.spec_from_file_location("sheet_trace", os.path.join(os.path.dirname(os.path.abspath(__file__)), "trace.py"))
    tools = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tools)
    return tools


def edge_read(tools, folder, sheet, view):
    edge = tools.view_edge(folder, view, sheet["background"]["rgb"])
    if not edge["solid"]:
        raise SystemExit("compare: view '%s' has no outline to compare against" % view["name"])
    crop = view["crop_box"]
    size = (crop[2] - crop[0], crop[3] - crop[1])
    canvas = Image.new("L", (size[0] * EDGE_SAMPLES, size[1] * EDGE_SAMPLES), 0)
    draw = ImageDraw.Draw(canvas)
    loops = [(loop, 255) for loop in edge["solid"]] + [(loop, 0) for loop in edge["open"]]
    for loop, fill in sorted(loops, key=lambda item: -abs(tools.loop_area(item[0]))):
        draw.polygon([((x - crop[0]) * EDGE_SAMPLES, (y - crop[1]) * EDGE_SAMPLES) for x, y in loop], fill=fill)
    mask = np.asarray(canvas.resize(size, Image.BOX)) >= ALPHA_SOLID
    rows, cols = np.flatnonzero(mask.any(axis=1)), np.flatnonzero(mask.any(axis=0))
    box = [crop[0] + int(cols[0]), crop[1] + int(rows[0]), crop[0] + int(cols[-1]) + 1, crop[1] + int(rows[-1]) + 1]
    exact = edge["box"]
    return {"mask": mask, "box": box, "exact": exact,
            "inset": [(exact[0] + exact[2]) / 2.0 - (box[0] + box[2]) / 2.0, box[3] - exact[3]]}


def scale_read(known, sheet, trace, names, edges):
    views = {v["name"]: v for v in sheet["views"]}
    traced = {v["name"]: v for v in (trace or {}).get("views", [])}

    def pixels(name, side):
        box = (traced.get(name) or {}).get("edge_box") or edges(name)["exact"]
        return box[3] - box[1] if side == "height" else box[2] - box[0]

    if known:
        used = []
        for entry in known:
            target, studs = entry.split("=")
            name, _, side = target.partition(":")
            if name not in views or side not in ("height", "width"):
                raise SystemExit("--known %s: expected <view>:<height|width>=<studs> (views: %s)" % (entry, ", ".join(views)))
            used.append({"view": name, "side": side, "pixels": round(pixels(name, side), 2), "studs": float(studs),
                         "px_per_stud": pixels(name, side) / float(studs)})
        return float(np.mean([u["px_per_stud"] for u in used])), {"source": "--known", "from": used}
    for name in names:
        if (traced.get(name) or {}).get("px_per_stud"):
            return float(traced[name]["px_per_stud"]), {"source": "trace.json", "view": name}
    if sheet.get("scale"):
        used = [{"view": u["view"], "side": u["side"], "pixels": round(pixels(u["view"], u["side"]), 2), "studs": u["studs"],
                 "px_per_stud": pixels(u["view"], u["side"]) / u["studs"]} for u in sheet["scale"]["from"]]
        return float(np.mean([u["px_per_stud"] for u in used])), {"source": "sheet.json", "from": used}
    return None, {"source": "fitted to the model"}


def blender_run(args, job):
    jobPath = os.path.join(job["out"], "render_job.json")
    with open(jobPath, "w") as handle:
        json.dump(job, handle)
    if os.path.exists(job["result"]):
        os.remove(job["result"])
    if args.live:
        code = "import runpy; runpy.run_path(%r, init_globals={'COMPARE_JOB': %r}, run_name='compare_live')" % (
            os.path.abspath(__file__), jobPath)
        command = [sys.executable, os.path.abspath(args.bridge or BRIDGE), "-c", code]
    else:
        blender = args.blender or (BLENDER if os.path.exists(BLENDER) else "blender")
        opened = [job["model"]] if job["model"].lower().endswith(".blend") else ["--factory-startup"]
        command = [blender, "-b", *opened, "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", jobPath]
    with render_lock.held():
        done = subprocess.run(command, capture_output=True, text=True)
    if done.returncode != 0 or not os.path.exists(job["result"]):
        raise SystemExit("compare: Blender failed\n%s\n%s" % (done.stdout[-3000:], done.stderr[-3000:]))
    with open(job["result"]) as handle:
        rendered = json.load(handle)
    os.remove(jobPath)
    os.remove(job["result"])
    return rendered


def canvas_place(image, size, offset, fill):
    canvas = Image.new(image.mode, size, fill)
    canvas.paste(image, offset)
    return canvas


def model_scaled(mask, scale, anchor, part):
    origin = (math.floor(anchor[0] * (1 - scale)) - 1, math.floor(anchor[1] * (1 - scale)) - 1)
    size = (math.ceil(mask.shape[1] * scale) + 3, math.ceil(mask.shape[0] * scale) + 3)
    source = Image.fromarray(mask.astype(np.uint8) * 255)
    scaled = source.transform(size, Image.AFFINE, (1 / scale, 0, anchor[0] + (origin[0] - part[0] - anchor[0]) / scale,
                                                   0, 1 / scale, anchor[1] + (origin[1] - part[1] - anchor[1]) / scale),
                              Image.BILINEAR)
    return np.asarray(scaled) >= ALPHA_SOLID, origin


def fit_score(pairs, scale, parts):
    placed = []
    for sheetMask, modelMask, anchor in pairs:
        best = None
        for part in parts:
            scaled, origin = model_scaled(modelMask, scale, anchor, part)
            overlap = signal.fftconvolve(sheetMask.astype(np.float64), scaled[::-1, ::-1].astype(np.float64), mode="full")
            row, col = np.unravel_index(int(np.argmax(overlap)), overlap.shape)
            both = float(overlap[row, col])
            corner = (int(col) - scaled.shape[1] + 1, int(row) - scaled.shape[0] + 1)
            iou = both / (np.count_nonzero(sheetMask) + np.count_nonzero(scaled) - both)
            if not best or iou > best["iou"]:
                best = {"iou": iou, "shift": [corner[0] - origin[0] + part[0], corner[1] - origin[1] + part[1]],
                        "mask": scaled, "corner": corner}
        placed.append(best)
    return float(np.mean([p["iou"] for p in placed])), placed


def fit_solve(pairs):
    best = (1.0, *fit_score(pairs, 1.0, FIT_PARTS))
    steps = round(math.log(FIT_RANGE) / math.log(FIT_COARSE))
    for scale in [FIT_COARSE ** k for k in range(-steps, steps + 1) if k]:
        score, placed = fit_score(pairs, scale, FIT_PARTS[:1])
        if score > best[1] + FIT_GAIN:
            best = (scale, score, placed)
    coarse = best[0]
    for k in range(-FIT_FINE_STEPS, FIT_FINE_STEPS + 1):
        scale = coarse * (1 + k * FIT_FINE)
        score, placed = fit_score(pairs, scale, FIT_PARTS)
        if score > best[1] + FIT_GAIN:
            best = (scale, score, placed)
    return best[0], best[2]


def mask_box(mask):
    rows, cols = np.flatnonzero(mask.any(axis=1)), np.flatnonzero(mask.any(axis=0))
    if not len(rows):
        return [0, 0]
    return [int(cols[-1] - cols[0] + 1), int(rows[-1] - rows[0] + 1)]


def mask_numbers(sheetMask, modelMask):
    both = int(np.count_nonzero(sheetMask & modelMask))
    sheetOnly = int(np.count_nonzero(sheetMask & ~modelMask))
    modelOnly = int(np.count_nonzero(modelMask & ~sheetMask))
    union = max(both + sheetOnly + modelOnly, 1)
    return {"iou": round(both / union, 4), "mismatch_pct": round(100.0 * (sheetOnly + modelOnly) / union, 2),
            "sheet_only_pct": round(100.0 * sheetOnly / union, 2), "model_only_pct": round(100.0 * modelOnly / union, 2),
            "both_px": both, "sheet_only_px": sheetOnly, "model_only_px": modelOnly, "model_size_px": mask_box(modelMask)}


def overlay_draw(sheetImage, sheetMask, modelMask, outlines):
    rgb = np.asarray(sheetImage.convert("RGB")).astype(np.float32)
    grey = rgb.mean(axis=2, keepdims=True)
    both = sheetMask & modelMask
    rgb[both] = (rgb * (1 - AGREE_FADE) + grey * AGREE_FADE)[both]
    for mask, colour in ((sheetMask & ~modelMask, SHEET_ONLY), (modelMask & ~sheetMask, MODEL_ONLY)):
        rgb[mask] = rgb[mask] * (1 - TINT) + np.array(colour, np.float32) * TINT
    image = Image.fromarray(rgb.round().astype(np.uint8))
    draw = ImageDraw.Draw(image)
    for points in outlines:
        draw.line(points + points[:1], fill=OUTLINE, width=1)
    return image


def rows_edge(mask):
    filled = mask.any(axis=1)
    left = np.where(filled, mask.argmax(axis=1), -1)
    right = np.where(filled, mask.shape[1] - 1 - mask[:, ::-1].argmax(axis=1), -1)
    return filled, left, right


def rows_runs(delta, valid, side, toUp):
    runs, start = [], None
    sign = np.where(valid & (np.abs(delta) >= ROW_MIN), np.sign(delta), 0)
    for row in range(len(sign) + 1):
        if row < len(sign) and sign[row] != 0 and (start is None or sign[row] == sign[start]):
            if start is None:
                start = row
            continue
        if start is not None and row - start >= ROW_RUN:
            part = delta[start:row]
            runs.append({"side": side, "kind": "sheet wider" if sign[start] > 0 else "model wider",
                         "rows": [start, row - 1], "up_studs": [round(toUp(row - 0.5), 4), round(toUp(start + 0.5), 4)],
                         "max_px": int(np.abs(part).max()), "mean_px": round(float(np.abs(part).mean()), 2),
                         "area_px": int(np.abs(part).sum())})
        start = row if row < len(sign) and sign[row] != 0 else None
    return runs


def rows_measure(sheetMask, fittedMask, toUp, upAxis):
    sheetRows, sheetLeft, sheetRight = rows_edge(sheetMask)
    modelRows, modelLeft, modelRight = rows_edge(fittedMask)
    valid = sheetRows & modelRows
    left = np.where(valid, modelLeft - sheetLeft, 0)
    right = np.where(valid, sheetRight - modelRight, 0)
    runs = sorted(rows_runs(left, valid, "left", toUp) + rows_runs(right, valid, "right", toUp), key=lambda r: -r["area_px"])
    numbers = {"up_axis": upAxis, "min_px": ROW_MIN, "min_rows": ROW_RUN,
               "rows_off_px": int(np.count_nonzero(valid & ((np.abs(left) >= ROW_MIN) | (np.abs(right) >= ROW_MIN)))),
               "rows_px": int(np.count_nonzero(valid)), "runs": runs[:ROW_LIST]}
    height = sheetMask.shape[0]
    image = Image.new("RGB", (2 * ROW_COLUMN + GAP, height), PANEL)
    draw = ImageDraw.Draw(image)
    for column, delta in ((0, left), (ROW_COLUMN + GAP, right)):
        middle = column + ROW_COLUMN // 2
        for step in (-3, -2, -1, 1, 2, 3):
            draw.line([(middle + step * ROW_GAIN, 0), (middle + step * ROW_GAIN, height)], fill=(44, 47, 56))
        draw.line([(middle, 0), (middle, height)], fill=DIM)
        for row in np.flatnonzero(valid & (delta != 0)):
            end = middle + int(np.clip(delta[row] * ROW_GAIN, -ROW_COLUMN // 2, ROW_COLUMN // 2))
            draw.line([(middle, row), (end, row)], fill=SHEET_ONLY if delta[row] > 0 else MODEL_ONLY)
    return numbers, image


def runs_sample(runs):
    points, lengths = [np.zeros((0, 2))], [np.zeros(0)]
    for run in runs:
        run = np.asarray(run, np.float64)
        along = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(run, axis=0), axis=1))])
        if along[-1] <= 0:
            continue
        count = max(int(round(along[-1] / FEATURE_STEP)), 1)
        at = (np.arange(count) + 0.5) * along[-1] / count
        points.append(np.stack([np.interp(at, along, run[:, 0]), np.interp(at, along, run[:, 1])], axis=1))
        lengths.append(np.full(count, along[-1] / count))
    return np.vstack(points), np.concatenate(lengths)


def near_share(points, lengths, others, reach):
    if not len(points):
        return None, np.zeros(0, bool)
    if not len(others):
        return 0.0, np.zeros(len(points), bool)
    near = spatial.cKDTree(others).query(points)[0] <= reach
    return round(100.0 * float(lengths[near].sum() / lengths.sum()), 1), near


def edge_match(sheetImage, creases, featureRuns, modelMask, place, look):
    zoom = look["zoom"]
    crease, creaseLength = runs_sample(creases or [])
    model, modelLength = runs_sample(featureRuns)
    model = place(model)
    depth = ndi.distance_transform_edt(modelMask)
    cell = np.floor(model).astype(int)
    inside = (cell[:, 0] >= 0) & (cell[:, 0] < depth.shape[1]) & (cell[:, 1] >= 0) & (cell[:, 1] < depth.shape[0])
    inner = inside.copy()
    inner[inside] = depth[cell[inside, 1], cell[inside, 0]] >= FEATURE_INSET
    creaseShare, creaseNear = near_share(crease, creaseLength, model[inner], look["reach"])
    modelShare, modelNear = near_share(model[inner], modelLength[inner], crease, look["reach"])
    numbers = {"reach_px": look["reach"], "angle_deg": look["angle"],
               "crease_px": round(float(creaseLength.sum()), 1), "crease_matched_pct": creaseShare if creases is not None else None,
               "model_edge_px": round(float(modelLength[inner].sum()), 1),
               "model_edge_matched_pct": modelShare if creases is not None else None,
               "model_edge_at_outline_px": round(float(modelLength[~inner].sum()), 1)}

    rgb = np.asarray(sheetImage.convert("RGB")).astype(np.float32)
    rgb = (rgb * 0.5 + rgb.mean(axis=2, keepdims=True) * 0.5) * LOOK_DIM
    image = Image.fromarray(rgb.round().astype(np.uint8)).resize((sheetImage.width * zoom, sheetImage.height * zoom), Image.LANCZOS)
    draw = ImageDraw.Draw(image)
    dot = 0.5 * zoom
    for points, colour in ((model[~inner], MODEL_RIM), (model[inner][~modelNear], MODEL_ALONE), (model[inner][modelNear], MODEL_MATCHED),
                           (crease[~creaseNear], CREASE_ALONE), (crease[creaseNear], CREASE_MATCHED)):
        for x, y in points * zoom:
            draw.ellipse((x - dot, y - dot, x + dot, y + dot), fill=colour)
    return numbers, image


def image_flat(path, fill):
    image = Image.open(path).convert("RGBA")
    flat = Image.new("RGB", image.size, fill)
    flat.paste(image, (0, 0), image)
    flat.save(path)
    return flat


def look_read(outDir, name, prefix, sheetImage, creases, item, fitted, place, look, background):
    zoom = look["zoom"]
    files = {key: os.path.join("views", name, "%slook_%s.png" % (prefix, key)) for key in ("colour", "grey", "grey_34", "edges", "row")}
    numbers, edges = edge_match(sheetImage, creases, item["feature_edges"], fitted, place, look)
    edges.save(os.path.join(outDir, files["edges"]))
    panels = [("sheet", sheetImage.resize((sheetImage.width * zoom, sheetImage.height * zoom), Image.LANCZOS)),
              ("model, its materials" if not look["maps"] else "model, --maps", image_flat(os.path.join(outDir, files["colour"]), background)),
              ("plain grey, the view", image_flat(os.path.join(outDir, files["grey"]), LOOK_BACK)),
              ("plain grey, 3/4", image_flat(os.path.join(outDir, files["grey_34"]), LOOK_BACK)),
              ("edge match", edges)]
    return {"edge_match": numbers, "files": files}, panels


def round_measure(folder, outDir, sheet, axes, traced, rendered, prefix, edges, look):
    views = {v["name"]: v for v in sheet["views"]}
    scale = rendered["px_per_stud"]
    loaded = []
    for item in rendered["views"]:
        view = views[item["name"]]
        edge = edges(item["name"])
        pad, size, box, crop = item["pad"], tuple(item["size"]), edge["box"], view["crop_box"]
        origin = (box[0] - pad, box[1] - pad)
        offset = (crop[0] - origin[0], crop[1] - origin[1])
        sheetImage = canvas_place(Image.open(os.path.join(folder, view["files"]["sheet"])).convert("RGB"), size, offset,
                                  tuple(sheet["background"]["rgb"]))
        sheetMask = np.asarray(canvas_place(Image.fromarray(edge["mask"].astype(np.uint8) * 255), size, offset, 0)) > 0
        modelPath = os.path.join(outDir, "views", view["name"], prefix + "model.png")
        modelMask = np.asarray(Image.open(modelPath).convert("RGBA"))[:, :, 3] >= ALPHA_SOLID
        Image.fromarray(modelMask.astype(np.uint8) * 255).save(modelPath)
        anchor = (pad + (box[2] - box[0]) / 2.0, pad + float(box[3] - box[1]))
        loaded.append((item, view, origin, sheetImage, sheetMask, modelMask, anchor, box))

    ratio, placed = fit_solve([(sheetMask, modelMask, anchor) for _, _, _, _, sheetMask, modelMask, anchor, _ in loaded])
    seen = {"x": [], "y": [], "z": []}
    measured, tiles = [], []
    for (item, view, origin, sheetImage, sheetMask, modelMask, anchor, box), fit in zip(loaded, placed):
        name, size = view["name"], tuple(item["size"])
        fitted = np.asarray(canvas_place(Image.fromarray(fit["mask"].astype(np.uint8) * 255), size, fit["corner"], 0)) > 0
        zeroAt = (size[0] / 2.0 - item["centre"][0] * scale, size[1] / 2.0 + item["centre"][1] * scale)
        along = (((anchor[0] - zeroAt[0]) * (1 - ratio) + fit["shift"][0]) / scale,
                 -((anchor[1] - zeroAt[1]) * (1 - ratio) + fit["shift"][1]) / scale)
        offset = {}
        for axis, value in zip(axes[name], along):
            offset[axis[1]] = round(value * (1 if axis[0] == "+" else -1), 5)
            seen[axis[1]].append(offset[axis[1]])
        outlines = []
        for part in (traced.get(name) or {}).get("parts", []):
            for loop in [part["outline"]] + part.get("holes", []):
                outlines.append([(x - origin[0], y - origin[1]) for x, y in loop["px"]])
        files = {"model": prefix + "model.png", "overlay_raw": prefix + "overlay_raw.png", "overlay_fit": prefix + "overlay_fit.png"}
        files = {key: os.path.join("views", name, value) for key, value in files.items()}
        rawOverlay = overlay_draw(sheetImage, sheetMask, modelMask, outlines)
        fitOverlay = overlay_draw(sheetImage, sheetMask, fitted, outlines)
        rawOverlay.save(os.path.join(outDir, files["overlay_raw"]))
        fitOverlay.save(os.path.join(outDir, files["overlay_fit"]))
        raw, fit_ = mask_numbers(sheetMask, modelMask), mask_numbers(sheetMask, fitted)
        upSign = 1 if axes[name][1][0] == "+" else -1
        toUp = lambda row, anchor=anchor, shift=fit["shift"], zeroAt=zeroAt: upSign * (
            zeroAt[1] - (anchor[1] + (row - anchor[1] - shift[1]) / ratio)) / scale
        rows, rowsImage = rows_measure(sheetMask, fitted, toUp, axes[name][1])
        files["rows"] = os.path.join("views", name, prefix + "rows.png")
        rowsImage.save(os.path.join(outDir, files["rows"]))
        looked, panels = None, None
        if look:
            creases = None
            if (traced.get(name) or {}).get("has_depth"):
                creases = [[(x - origin[0], y - origin[1]) for x, y in crease["px"]]
                           for part in traced[name]["parts"] for crease in part["creases"] or []]
            place = lambda points, anchor=anchor, shift=fit["shift"]: np.asarray(anchor) + (points - np.asarray(anchor)) * ratio + np.asarray(shift)
            looked, panels = look_read(outDir, name, prefix, sheetImage, creases, item, fitted, place, look,
                                     tuple(sheet["background"]["rgb"]))
        measured.append({
            "name": name, "axes": {"right": axes[name][0], "up": axes[name][1]}, "box": box, "pad": item["pad"],
            "origin_px": list(origin), "camera_centre_studs": [round(c, 5) for c in item["centre"]],
            "sheet_size_px": [box[2] - box[0], box[3] - box[1]], "sheet_px": raw["both_px"] + raw["sheet_only_px"],
            "model_size_studs": item["model_studs"], "raw": raw,
            "fitted": {**fit_, "shift_px": fit["shift"], "offset_studs": offset},
            "mismatch_from_scale_and_position_pct": round(raw["mismatch_pct"] - fit_["mismatch_pct"], 2),
            "mismatch_from_shape_pct": fit_["mismatch_pct"],
            "rows": rows, "trace_outline": bool(outlines), "look": looked, "files": files})
        tiles.append((measured[-1], sheetImage, rawOverlay, fitOverlay, panels, rowsImage))
    offset = {axis: round(float(np.mean(values)), 5) if values else 0.0 for axis, values in seen.items()}
    fit = {"scale_ratio": round(ratio, 4), "offset_studs": offset, "axes_not_seen": [a for a, v in seen.items() if not v],
           "mean_iou_raw": round(float(np.mean([m["raw"]["iou"] for m in measured])), 4),
           "mean_iou_fitted": round(float(np.mean([m["fitted"]["iou"] for m in measured])), 4)}
    return {"fit": fit, "views": measured}, tiles


def fit_text(fit):
    offset = "  ".join("%s %+.4f" % (axis, value) for axis, value in fit["offset_studs"].items() if axis not in fit["axes_not_seen"])
    return "model needs x%.4f, then move %s studs" % (fit["scale_ratio"], offset)


def view_text(numbers):
    return "%s  raw IoU %.3f -> fitted %.3f" % (numbers["name"], numbers["raw"]["iou"], numbers["fitted"]["iou"])


def split_text(numbers):
    return "mismatch %.1f%% = %.1f scale and position + %.1f shape" % (
        numbers["raw"]["mismatch_pct"], numbers["mismatch_from_scale_and_position_pct"], numbers["mismatch_from_shape_pct"])


def edges_text(numbers):
    match = (numbers.get("look") or {}).get("edge_match")
    if not match:
        return "edge match: not measured"
    if match["crease_matched_pct"] is None and match["model_edge_matched_pct"] is None:
        return "edge match: no creases traced for this view"
    share = lambda value: "none to match" if value is None else "%.0f%%" % value
    return "edge match within %g px: sheet creases with a model edge %s, model edges with a crease %s" % (
        match["reach_px"], share(match["crease_matched_pct"]), share(match["model_edge_matched_pct"]))


def look_draw(outDir, title, subtitle, tiles):
    rows = []
    for numbers, _, _, _, panels, _ in tiles:
        row = Image.new("RGB", (GAP + sum(image.width + GAP for _, image in panels), 54 + max(image.height for _, image in panels) + GAP), PANEL)
        draw = ImageDraw.Draw(row)
        draw.text((GAP, 4), "%s   %s" % (numbers["name"], edges_text(numbers)), fill=TEXT, font=font(15))
        x = GAP
        for text, image in panels:
            draw.text((x, 30), text, fill=DIM, font=font(13))
            row.paste(image, (x, 54))
            x += image.width + GAP
        row.save(os.path.join(outDir, numbers["look"]["files"]["row"]))
        rows.append(row)
    head = Image.new("RGB", (max(max(row.width for row in rows), 1500), HEADER), PANEL)
    draw = ImageDraw.Draw(head)
    draw.text((GAP, 10), title, fill=TEXT, font=font(18))
    draw.text((GAP, 36), subtitle, fill=DIM, font=font(13))
    x = head.width - 880
    for colour, text in ((CREASE_MATCHED, "crease, model edge near"), (CREASE_ALONE, "crease, no model edge"),
                         (MODEL_MATCHED, "model edge, crease near"), (MODEL_ALONE, "model edge, no crease"),
                         (MODEL_RIM, "model edge at its outline")):
        draw.rectangle([x, 14, x + 14, 28], fill=colour)
        draw.text((x + 20, 13), text, fill=TEXT, font=font(12))
        x += 176
    return images_stack([head] + rows)


def review_draw(title, subtitle, tiles):
    width = GAP + sum(3 * sheetImage.width + 3 * GAP + rows.width + GAP for _, sheetImage, _, _, _, rows in tiles)
    height = HEADER + CAPTION + max(sheetImage.height for _, sheetImage, _, _, _, _ in tiles) + GAP
    canvas = Image.new("RGB", (max(width, 1100), height), PANEL)
    draw = ImageDraw.Draw(canvas)
    draw.text((GAP, 10), title, fill=TEXT, font=font(18))
    draw.text((GAP, 36), subtitle, fill=DIM, font=font(13))
    legend = canvas.width - 420
    for colour, text, x in ((SHEET_ONLY, "sheet only", 0), (MODEL_ONLY, "model only", 130), (OUTLINE, "trace outline", 260)):
        draw.rectangle([legend + x, 14, legend + x + 14, 28], fill=colour)
        draw.text((legend + x + 20, 13), text, fill=TEXT, font=font(13))
    x = GAP
    for numbers, sheetImage, rawOverlay, fitOverlay, _, rowsImage in tiles:
        step = sheetImage.width + GAP
        draw.text((x, HEADER), "%s   %s" % (view_text(numbers), split_text(numbers)), fill=TEXT, font=font(14))
        for column, (image, key, text) in enumerate(((sheetImage, None, "sheet"), (rawOverlay, "raw", "raw placement"),
                                                    (fitOverlay, "fitted", "fitted"))):
            lines = [text, "%d x %d px" % tuple(numbers["sheet_size_px"])]
            if key:
                part = numbers[key]
                lines = ["%s  IoU %.3f" % (text, part["iou"]), "red %.1f%%  blue %.1f%%  model %d x %d px" % (
                    part["sheet_only_pct"], part["model_only_pct"], *part["model_size_px"])]
            draw.text((x + column * step, HEADER + 22), lines[0], fill=TEXT, font=font(12))
            draw.text((x + column * step, HEADER + 38), lines[1], fill=DIM, font=font(11))
            canvas.paste(image, (x + column * step, HEADER + CAPTION))
        rows = numbers["rows"]
        draw.text((x + 3 * step, HEADER + 22), "edge per row, x%d" % ROW_GAIN, fill=TEXT, font=font(12))
        draw.text((x + 3 * step, HEADER + 38), "left | right  %d of %d rows off" % (rows["rows_off_px"], rows["rows_px"]),
                  fill=DIM, font=font(11))
        canvas.paste(rowsImage, (x + 3 * step, HEADER + CAPTION))
        x += 3 * step + rowsImage.width + GAP
    return canvas


def images_stack(images):
    canvas = Image.new("RGB", (max(i.width for i in images), sum(i.height for i in images)), PANEL)
    top = 0
    for image in images:
        canvas.paste(image, (0, top))
        top += image.height
    return canvas


def progress_row(label, tiles):
    captionFont = font(12)
    row, x = [], GAP
    for numbers, _, rawOverlay, fitOverlay, _, _ in tiles:
        zoom = STRIP_HEIGHT / rawOverlay.height
        size = (max(1, round(rawOverlay.width * zoom)), STRIP_HEIGHT)
        texts = [view_text(numbers), split_text(numbers), edges_text(numbers)]
        width = max(2 * size[0] + GAP // 2, max(int(captionFont.getlength(t)) for t in texts))
        row.append((x, size, texts, rawOverlay, fitOverlay))
        x += width + 2 * GAP
    labelFont = font(14)
    image = Image.new("RGB", (max(x, int(labelFont.getlength(label)) + 2 * GAP), STRIP_LABEL + STRIP_HEIGHT + STRIP_CAPTION + GAP),
                      PANEL)
    draw = ImageDraw.Draw(image)
    draw.text((GAP, 6), label, fill=TEXT, font=labelFont)
    for x, size, texts, rawOverlay, fitOverlay in row:
        image.paste(rawOverlay.resize(size, Image.LANCZOS), (x, STRIP_LABEL))
        image.paste(fitOverlay.resize(size, Image.LANCZOS), (x + size[0] + GAP // 2, STRIP_LABEL))
        draw.text((x, STRIP_LABEL + STRIP_HEIGHT + 4), texts[0], fill=TEXT, font=captionFont)
        draw.text((x, STRIP_LABEL + STRIP_HEIGHT + 20), texts[1], fill=DIM, font=captionFont)
        draw.text((x, STRIP_LABEL + STRIP_HEIGHT + 36), texts[2], fill=DIM, font=captionFont)
    return image


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("folder")
    parser.add_argument("model", nargs="?")
    parser.add_argument("--view", action="append", metavar="VIEW=RIGHT,UP")
    parser.add_argument("--axes")
    parser.add_argument("--trace")
    parser.add_argument("--out")
    parser.add_argument("--known", action="append", metavar="VIEW:height|width=STUDS")
    parser.add_argument("--objects")
    parser.add_argument("--collection")
    parser.add_argument("--frame", type=int)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--live", action="store_true")
    parser.add_argument("--label")
    parser.add_argument("--no-look", action="store_true")
    parser.add_argument("--maps", metavar="COLOR.png")
    parser.add_argument("--edge-angle", type=float, default=FEATURE_ANGLE)
    parser.add_argument("--edge-reach", type=float, default=FEATURE_REACH)
    parser.add_argument("--blender")
    parser.add_argument("--bridge")
    args = parser.parse_args()
    if args.live and (args.model or not args.objects):
        raise SystemExit("compare: --live compares the open Blender scene: name its objects with --objects and give no model file")
    if not args.live and not args.model:
        raise SystemExit("compare: give a model file, or --live with --objects")
    folder = os.path.abspath(args.folder)
    model = os.path.abspath(args.model) if args.model else None
    modelName = os.path.basename(model) if model else "open scene: " + args.objects
    outDir = os.path.abspath(args.out) if args.out else os.path.join(folder, "compare")
    with open(os.path.join(folder, "sheet.json")) as handle:
        sheet = json.load(handle)
    views = {v["name"]: v for v in sheet["views"]}
    axes = axes_read(args.view, args.axes, views)
    tracePath = os.path.join(os.path.abspath(args.trace) if args.trace else folder, "trace.json")
    trace = None
    if os.path.exists(tracePath):
        with open(tracePath) as handle:
            trace = json.load(handle)
    traced = {v["name"]: v for v in (trace or {}).get("views", [])}
    tools, found = trace_tools(), {}

    def edges(name):
        if name not in found:
            found[name] = edge_read(tools, folder, sheet, views[name])
        return found[name]

    scale, scaleFrom = scale_read(args.known, sheet, trace, list(axes), edges)
    look = None
    if not args.no_look:
        maps = None
        if args.maps:
            colour = os.path.abspath(args.maps)
            if not os.path.exists(colour):
                raise SystemExit("--maps %s: no such file" % args.maps)
            maps = {"color": colour}
            for key in ("roughness", "metalness", "normal"):
                path = os.path.join(os.path.dirname(colour), os.path.basename(colour).replace("Color", key.capitalize()))
                if path != colour and os.path.exists(path):
                    maps[key] = path
        tallest = max(max(edges(name)["box"][2] - edges(name)["box"][0], edges(name)["box"][3] - edges(name)["box"][1]) for name in axes)
        look = {"zoom": int(min(max(round(LOOK_LONG / (tallest + 2.0 * MIN_PAD)), 1), LOOK_ZOOM_MAX)), "angle": args.edge_angle,
                "reach": args.edge_reach, "maps": maps}

    for name in axes:
        os.makedirs(os.path.join(outDir, "views", name), exist_ok=True)
    job = {"model": model, "objects": args.objects.split(",") if args.objects else None, "collection": args.collection,
           "frame": args.frame, "px_per_stud": scale, "out": outDir, "result": os.path.join(outDir, "render_result.json"),
           "apply": None, "prefix": "", "look": look,
           "views": [{"name": name, "right": pair[0], "up": pair[1], "centre": None, "inset": edges(name)["inset"],
                      "box": [edges(name)["box"][2] - edges(name)["box"][0], edges(name)["box"][3] - edges(name)["box"][1]]}
                     for name, pair in axes.items()]}
    rendered = blender_run(args, job)
    scale = rendered["px_per_stud"]
    if "fitted" in rendered:
        scaleFrom["from"] = rendered["fitted"]
    rounds = [("measured", *round_measure(folder, outDir, sheet, axes, traced, rendered, "", edges, look))]

    applied = None
    if args.apply:
        fit = rounds[0][1]["fit"]
        copy = None
        if model:
            stem, kind = os.path.splitext(os.path.basename(model))
            copy = os.path.join(outDir, stem + "_fitted" + kind)
        centres = {v["name"]: v["centre"] for v in rendered["views"]}
        job.update({"px_per_stud": scale, "prefix": "applied_",
                    "apply": {"scale": fit["scale_ratio"], "offset": [fit["offset_studs"][a] for a in "xyz"], "copy": copy},
                    "views": [{**v, "centre": centres[v["name"]]} for v in job["views"]]})
        moved = blender_run(args, job)
        rounds.append(("applied", *round_measure(folder, outDir, sheet, axes, traced, moved, "applied_", edges, look)))
        applied = {"scale_ratio": fit["scale_ratio"], "offset_studs": fit["offset_studs"], "objects_moved": moved["moved"],
                   "model": copy or "the open Blender scene, not saved", **rounds[1][1]}

    resultPath = os.path.join(outDir, "compare.json")
    progressPath = os.path.join(outDir, "progress.png")
    history = []
    if os.path.exists(resultPath) and os.path.exists(progressPath):
        with open(resultPath) as handle:
            history = json.load(handle).get("history", [])
    stamp = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    strips = [Image.open(progressPath).convert("RGB")] if history else []
    reviews, looks, lines = [], [], []
    for kind, result, tiles in rounds:
        run = len(history) + 1
        name = modelName if kind == "measured" else "%s with the fit applied" % modelName
        history.append({"run": run, "time": stamp, "label": args.label, "model": name, "round": kind,
                        "px_per_stud": round(scale, 3), "fit": result["fit"],
                        "views": {m["name"]: {"iou_raw": m["raw"]["iou"], "iou_fitted": m["fitted"]["iou"],
                                              "mismatch_pct": m["raw"]["mismatch_pct"],
                                              "mismatch_from_scale_and_position_pct": m["mismatch_from_scale_and_position_pct"],
                                              "mismatch_from_shape_pct": m["mismatch_from_shape_pct"],
                                              "edge_match": (m["look"] or {}).get("edge_match")} for m in result["views"]}})
        label = "run %d   %s   %s%s   %s" % (run, stamp, name, "   " + args.label if args.label else "", fit_text(result["fit"]))
        strips.append(progress_row(label, tiles))
        reviews.append(review_draw("%s  against  %s" % (name, os.path.basename(sheet["sheet"])),
                                   "run %d   %.3f px per stud (%s)   %s   %s" % (run, scale, scaleFrom["source"],
                                                                                 fit_text(result["fit"]), stamp), tiles))
        if look:
            looks.append(look_draw(outDir, "%s  beside  %s" % (name, os.path.basename(sheet["sheet"])),
                                   "run %d   %s   x%d the sheet's pixels   model edges: sharp-marked, open, or between faces "
                                   "over %g degrees, seen from the view" % (run, stamp, look["zoom"], look["angle"]), tiles))
        lines.append("run %d %s: %s" % (run, kind, fit_text(result["fit"])))
        for m in result["views"]:
            lines.append("  %s   %s" % (view_text(m), split_text(m)))
            if look:
                lines.append("    " + edges_text(m))
    images_stack(strips).save(progressPath)
    images_stack(reviews).save(os.path.join(outDir, "compare.png"))
    if look:
        images_stack(looks).save(os.path.join(outDir, "look.png"))

    notes = [] if trace else ["no trace.json at %s: overlays carry no outline" % tracePath]
    if "fitted" in rendered:
        notes.append("no known size: the scale was fitted to the model, so scale_ratio only compares proportions")
    if trace and any("edge_box" not in v for v in trace["views"]):
        notes.append("trace.json has no edge_box: it was traced before sizes were counted on the colour edge, so its scale "
                     "counts sheet_read's wider mask; run trace.py again")
    if look and not any((traced.get(name) or {}).get("has_depth") for name in axes):
        notes.append("no traced creases for the compared views (no trace.json, or no depth map): the edge match has no numbers")
    for name in axes:
        own = (traced.get(name) or {}).get("px_per_stud")
        if own and abs(own - scale) / scale > 0.005:
            notes.append("%s: trace.json has this view at %.3f px per stud, compared at %.3f" % (name, own, scale))
    result = {
        "sheet": sheet["sheet"], "sheet_read": folder, "trace": tracePath if trace else None, "model": model or modelName,
        "collection": args.collection, "frame": rendered["frame"], "objects": rendered["objects"], "time": stamp,
        "scale": {"px_per_stud": round(scale, 3), **scaleFrom},
        "edge": "the sheet's silhouette is its colour edge, where the anti-aliased rim is half object (trace.py's "
                "view_edge), not sheet_read's wider mask; a view's box is that silhouette's",
        "look": look,
        "format": {
            "axes": "the model's Blender world axes shown as image-right and image-up",
            "raw": "the render placed with the model's bounding box centred across the view's bbox and its lowest point "
                   "on the bbox's bottom edge, at scale.px_per_stud",
            "fitted": "raw, then the silhouette scaled by fit.scale_ratio (one ratio for every view, about the bottom "
                      "centre of the view's bbox) and moved by shift_px (half pixels, each view its own) to the highest "
                      "mean IoU; rotation is never changed",
            "fit.scale_ratio": "the size the model needs as a ratio of its current size",
            "fit.offset_studs": "after scaling the model by scale_ratio about its world origin, the move along its world "
                                "axes that puts it where the fit has it; an axis is the mean of the views that show it "
                                "(each view's own is in fitted.offset_studs), 0 for axes_not_seen. It is measured from "
                                "the raw placement: the sheet does not say where the model's origin is",
            "iou": "pixels both have / pixels either has",
            "mismatch_pct": "100 x (1 - iou): sheet_only_pct (red) + model_only_pct (blue), shares of the pixels either has",
            "mismatch_from_scale_and_position_pct": "the raw mismatch the fit removes",
            "mismatch_from_shape_pct": "the mismatch left at the fitted placement",
            "origin_px": "the sheet pixel at the top-left corner of the view's images, which are its bbox with pad pixels "
                         "on every side",
            "applied": "--apply: the model scaled and moved by the fit, rendered through the first round's cameras and "
                       "measured again",
            "look.files": "per view, at look.zoom times the sheet's pixels: colour = the model through the view's camera "
                          "with its materials (or --maps) under an even white world and one soft sun; grey = plain grey, "
                          "studio light, the view; grey_34 = the same turned %g degrees and raised %g; edges = the edge "
                          "match drawn over the dimmed sheet; row = all of them beside the sheet" % (LOOK_TURN, LOOK_TILT),
            "look.edge_match": "sheet creases are trace.json's ridges and valleys; model edges are the mesh edges marked "
                               "sharp, open, or between faces over angle_deg, where the view's camera sees them, at the "
                               "fitted placement; those within %g px of the model's own outline are left out "
                               "(model_edge_at_outline_px). crease_matched_pct = the share of crease length with a model "
                               "edge within reach_px (low: facets the sheet has and the model lacks); "
                               "model_edge_matched_pct = the share of model edge length with a crease within reach_px "
                               "(low: edges the sheet doesn't draw); null = nothing to measure" % FEATURE_INSET,
        },
        "files": {"review": "compare.png", "progress": "progress.png", **({"look": "look.png"} if look else {})},
        "notes": notes, **rounds[0][1], "applied": applied, "history": history,
    }
    with open(resultPath, "w") as handle:
        json.dump(result, handle, indent=1)

    print("scale %.3f px per stud (%s)" % (scale, scaleFrom["source"]))
    for line in lines + ["note: " + n for n in notes]:
        print(line)
    for view in rounds[-1][1]["views"]:
        rows = view["rows"]
        print("  %s edge per row: %d of %d rows off by %d px or more; longest runs:" % (
            view["name"], rows["rows_off_px"], rows["rows_px"], rows["min_px"]))
        for run in rows["runs"]:
            print("    %s %s, %s %+.4f to %+.4f, up to %d px (mean %.1f)" % (
                run["side"], run["kind"], rows["up_axis"], run["up_studs"][0], run["up_studs"][1], run["max_px"], run["mean_px"]))
    if applied:
        print("applied to " + applied["model"])
    print(os.path.join(outDir, "compare.png"))
    if look:
        print(os.path.join(outDir, "look.png"))
    print(progressPath)


if bpy is None:
    if __name__ == "__main__":
        main()
elif "COMPARE_JOB" in globals():
    blender_render(globals()["COMPARE_JOB"])
elif __name__ == "__main__":
    blender_render(sys.argv[sys.argv.index("--") + 1])
