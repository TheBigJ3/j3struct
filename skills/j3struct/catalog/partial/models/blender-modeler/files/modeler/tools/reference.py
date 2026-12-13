"""Loads what trace.py and sheet_read.py found into Blender and into numpy arrays, so a model is built on the sheet's
own numbers. It only loads: it does not say what a part is, how thick it is, how to build it or where it belongs.
Input is a trace.py output folder (its trace.json names the sheet_read.py folder, relative to itself; --sheet-read
overrides it). Each loaded view is named with the model axes it shows, as in compare.py: --view side=-y,+z means
image-right is the model's -Y and image-up its +Z in Blender's world axes; --axes reads the same pairs from a json
{"side": ["-y", "+z"]}. With --view only the named views load (--view side alone takes its axes from --axes); with
--axes alone, every view in the file.
Scale, per view: --known (one scale for every loaded view), else trace.json's for that view, else sheet.json's; a view
with none is refused. A known size counts the pixels between the sheet's colour edges (trace.json's edge_box), not
across sheet_read's wider mask. With --align the scale is compare.json's, the one its placement was measured at.
Placement: a view lies flat on the plane through the origin that it sees (--plane <view>=<studs> moves it along the
axis toward its viewer). By default its box's bottom row is at 0 on the up axis and the box is centred on 0 on the
right axis. --align <compare.json> puts the view's box where compare.py's cameras saw it: the place its fit moves the
model to, so the reference lies on a model that has had the fit applied.

--live builds it in the open Blender through the bridge (modeler/tools/bl.py), which is never saved: a
Reference collection with one child collection ref_<view> per view, holding per part ref_<view>_<part>_outline (closed
edge mesh), _hole<n> (closed), _ridge<n> and _valley<n> (open polylines), numbered from 1 in trace.json's order, and
ref_<view>_sheet, the view's sheet crop as an image empty on the same plane, drawn behind everything. The objects sit
at the world origin with their vertices in model space, in studs. They are wire objects coloured per kind (outline
yellow, hole cyan, ridge green, valley magenta), drawn in front, hidden from renders and not selectable; the 3D
viewports are switched to object wire colours so the kinds show. Running it again replaces the collection; --clear
removes it with its meshes and images. Without --live it prints what it would load and touches nothing.

Inside Blender or plain Python (numpy; PIL outside Blender):
    import reference
    views = reference.load(trace_dir, {"side": ("-y", "+z")}, sheet_read=None, known=None, align=None, plane=None)
    part = views["side"]["parts"]["part1"]
    part["outline"]                  (N, 3) model space, closed (the last point joins the first)
    part["outline_studs"]            (N, 2) x right, y up from the view's bottom-left corner; ["outline_px"] sheet pixels
    part["holes"], ["holes_studs"]   lists of (N, 3) and (N, 2) arrays
    part["creases"]                  list of {"kind": "ridge"|"valley", "points": (N, 3), "studs": (N, 2), "px", "slope_change"}
    reference.depth_along(view, p0, p1, n)   (n,) depth.png sampled from p0 to p1, each (x, y, z) model space or (x, y) studs
    reference.depth_grid(view, part)         {"depth": (H, W), "mask", "x_studs": (W,), "y_studs": (H,), "bbox"}
    reference.engraving(view, part)          the same with "engraving": 0 none, just above 0 the surface rim, 1 the deepest
    reference.engraving_core(view, part)     the same with "core": True on the engraving's red core
    reference.width_profile(view, part, along="up")  the outline's extent across, at every sheet pixel row along
        "up" (or column along "right"): "at_studs" (n,) the station, "low_studs"/"high_studs" the outermost crossings,
        "half_studs" half the width, "centre_model" (n, 3) the mid point; NaN where the outline doesn't reach
    reference.studs_to_model(view, points), reference.model_to_studs(view, points)
    reference.show(views), reference.clear()   Blender only
Depth values are sheet_read.py's registered depth.png over 65535: 1 nearest the viewer, lower farther, NaN off the
shape. It is relative relief, stretched per view to the full grey range, not a measured distance: read which way a
face slopes and where it turns from it, never a thickness. Arrays come from trace.json's px (0.01 px), so they agree
with its studs, which are rounded to 0.0001, to that rounding.

/opt/homebrew/anaconda3/bin/python3 modeler/tools/reference.py <trace folder> --view <view>=<right>,<up> [--view ...]
    [--axes <json>] [--sheet-read <folder>] [--known <view>:<height|width>=<studs>] [--align <compare.json>]
    [--plane <view>=<studs>] [--live] [--bridge <bl.py>]
/opt/homebrew/anaconda3/bin/python3 modeler/tools/reference.py --clear [--bridge <bl.py>]
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

try:
    import bpy
    from mathutils import Matrix
except ImportError:
    bpy = None

AXES = {"+x": (1, 0, 0), "-x": (-1, 0, 0), "+y": (0, 1, 0), "-y": (0, -1, 0), "+z": (0, 0, 1), "-z": (0, 0, -1)}
BRIDGE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bl.py")
COLLECTION = "Reference"
COLOURS = {"outline": (1.0, 0.85, 0.0, 1.0), "hole": (0.0, 0.85, 1.0, 1.0), "ridge": (0.2, 1.0, 0.3, 1.0),
           "valley": (1.0, 0.25, 0.9, 1.0)}
DEPTH_TOP = 65535.0


def axes_read(axes, path, views):
    stored = {}
    if path:
        with open(path) as handle:
            stored = {name: [a.lower() for a in pair] for name, pair in json.load(handle).items()}
    if isinstance(axes, dict):
        pairs = {name: [a.lower() for a in pair] for name, pair in axes.items()}
    elif axes:
        pairs = {}
        for entry in axes:
            name, _, pair = entry.partition("=")
            if not pair and name not in stored:
                raise ValueError("--view %s: give its axes, --view %s=<right>,<up>, or an --axes json that has it" % (name, name))
            pairs[name] = pair.lower().split(",") if pair else stored[name]
    else:
        pairs = stored
    if not pairs:
        raise ValueError("reference: name the views to load, e.g. --view side=+y,+z (views: %s)" % ", ".join(views))
    for name, pair in pairs.items():
        if name not in views:
            raise ValueError("--view %s: no such view (views: %s)" % (name, ", ".join(views)))
        if len(pair) != 2 or any(a not in AXES for a in pair) or pair[0][1] == pair[1][1]:
            raise ValueError("--view %s: expected <right>,<up> as two different axes out of %s" % (name, " ".join(AXES)))
    return pairs


def edge_side(sheet, traced, name, side):
    box = (traced.get(name) or {}).get("edge_box")
    if not box:
        return {v["name"]: v for v in sheet["views"]}[name][side]
    return box[3] - box[1] if side == "height" else box[2] - box[0]


def scale_read(known, sheet, traced, compare, names):
    views = {v["name"]: v for v in sheet["views"]}
    if compare:
        if known:
            raise ValueError("reference: --align loads at compare.json's scale; leave --known out")
        return {name: (float(compare["scale"]["px_per_stud"]), "compare.json") for name in names}
    if known:
        used = []
        for entry in known:
            target, studs = entry.split("=")
            name, _, side = target.partition(":")
            if name not in views or side not in ("height", "width"):
                raise ValueError("--known %s: expected <view>:<height|width>=<studs> (views: %s)" % (entry, ", ".join(views)))
            used.append(edge_side(sheet, traced, name, side) / float(studs))
        return {name: (float(np.mean(used)), "--known") for name in names}
    scales = {}
    for name in names:
        if traced[name].get("px_per_stud"):
            scales[name] = (float(traced[name]["px_per_stud"]), "trace.json")
        elif sheet.get("scale"):
            scales[name] = (float(np.mean([edge_side(sheet, traced, u["view"], u["side"]) / u["studs"]
                                           for u in sheet["scale"]["from"]])), "sheet.json")
        else:
            raise ValueError("reference: view '%s' has no scale; give --known <view>:<height|width>=<studs>" % name)
    return scales


def view_corner(view, crop, scale, compared):
    if not compared:
        return -(crop[2] - crop[0]) / 2.0 / scale, 0.0
    if [compared["axes"]["right"], compared["axes"]["up"]] != list(view["axes"]):
        raise ValueError("--align: compare.json has %s as %s,%s, not %s,%s" % (
            view["name"], compared["axes"]["right"], compared["axes"]["up"], *view["axes"]))
    box, centre = compared["box"], compared["camera_centre_studs"]
    return (centre[0] + (crop[0] - (box[0] + box[2]) / 2.0) / scale,
            centre[1] - (crop[3] - (box[1] + box[3]) / 2.0) / scale)


def points_studs(px, crop, scale):
    px = np.asarray(px, np.float64).reshape(-1, 2)
    return np.stack([(px[:, 0] - crop[0]) / scale, (crop[3] - px[:, 1]) / scale], axis=1)


def studs_to_model(view, points):
    points = np.asarray(points, np.float64)
    return view["origin"] + points[..., :1] * view["right"] + points[..., 1:2] * view["up"]


def model_to_studs(view, points):
    offset = np.asarray(points, np.float64) - view["origin"]
    return np.stack([offset @ view["right"], offset @ view["up"]], axis=-1)


def part_read(view, source):
    crop, scale = view["crop_box"], view["px_per_stud"]

    def both(px):
        studs = points_studs(px, crop, scale)
        return studs_to_model(view, studs), studs

    outline, outlineStuds = both(source["outline"]["px"])
    holes = [both(hole["px"]) for hole in source["holes"]]
    creases = []
    for crease in source["creases"] or []:
        points, studs = both(crease["px"])
        creases.append({"kind": crease["kind"], "points": points, "studs": studs, "px": np.asarray(crease["px"], np.float64),
                        "slope_change": crease["slope_change"]})
    return {"index": source["index"], "name": source["name"], "bbox": list(source["bbox"]),
            "outline": outline, "outline_studs": outlineStuds, "outline_px": np.asarray(source["outline"]["px"], np.float64),
            "corner_index": list(source["outline"]["corner_index"]),
            "holes": [h[0] for h in holes], "holes_studs": [h[1] for h in holes],
            "holes_px": [np.asarray(hole["px"], np.float64) for hole in source["holes"]], "creases": creases}


def load(trace_dir, axes, sheet_read=None, known=None, align=None, plane=None, axes_file=None):
    traceDir = os.path.abspath(trace_dir)
    with open(os.path.join(traceDir, "trace.json")) as handle:
        trace = json.load(handle)
    folder = os.path.abspath(sheet_read) if sheet_read else os.path.normpath(os.path.join(traceDir, trace["sheet_read"]))
    with open(os.path.join(folder, "sheet.json")) as handle:
        sheet = json.load(handle)
    traced = {v["name"]: v for v in trace["views"]}
    files = {v["name"]: v["files"] for v in sheet["views"]}
    pairs = axes_read(axes, axes_file, traced)
    compare = None
    if align:
        with open(align) as handle:
            compare = json.load(handle)
        missing = [name for name in pairs if name not in {v["name"] for v in compare["views"]}]
        if missing:
            raise ValueError("--align: compare.json did not compare %s" % ", ".join(missing))
    scales = scale_read(known, sheet, traced, compare, list(pairs))
    views = {}
    for name, pair in pairs.items():
        right, up = np.array(AXES[pair[0]], np.float64), np.array(AXES[pair[1]], np.float64)
        toward = np.cross(right, up)
        scale, source = scales[name]
        crop = list(traced[name]["crop_box"])
        view = {"name": name, "axes": tuple(pair), "right": right, "up": up, "toward": toward, "px_per_stud": scale,
                "scale_source": source, "crop_box": crop, "has_depth": bool(traced[name].get("has_depth")),
                "size_studs": ((crop[2] - crop[0]) / scale, (crop[3] - crop[1]) / scale),
                "plane": float((plane or {}).get(name, 0.0)), "align": None,
                "files": {key: os.path.join(folder, path) for key, path in files[name].items()}, "images": {}}
        compared = next((v for v in compare["views"] if v["name"] == name), None) if compare else None
        if compared:
            last = compare.get("applied") or compare
            view["align"] = {"compare": os.path.abspath(align), "round": "applied" if compare.get("applied") else "measured",
                             "model_needs": last["fit"]}
        across, height = view_corner(view, crop, scale, compared)
        view["origin"] = right * across + up * height + toward * view["plane"]
        view["parts"] = {}
        for source in traced[name]["parts"]:
            key = source["name"] if source["name"] not in view["parts"] else "%s_%d" % (source["name"], source["index"])
            view["parts"][key] = part_read(view, source)
        views[name] = view
    return views


def image_read(path):
    try:
        from PIL import Image
    except ImportError:
        image = bpy.data.images.load(path)
        image.colorspace_settings.name = "Non-Color"
        width, height = image.size
        flat = np.empty(width * height * image.channels, np.float32)
        image.pixels.foreach_get(flat)
        top = DEPTH_TOP if image.is_float else 255.0
        bpy.data.images.remove(image)
        return np.round(flat.reshape(height, width, -1)[::-1, :, 0].astype(np.float64) * top).astype(np.uint16)
    return np.asarray(Image.open(path)).astype(np.uint16)


def view_image(view, key):
    if key not in view["files"]:
        raise ValueError("reference: view '%s' has no %s.png (sheet_read.py ran without --depth)" % (view["name"], key))
    if key not in view["images"]:
        view["images"][key] = image_read(view["files"][key])
    return view["images"][key]


def depth_along(view, p0, p1, n):
    ends = [np.asarray(p, np.float64) for p in (p0, p1)]
    ends = [model_to_studs(view, p) if p.shape[-1] == 3 else p for p in ends]
    studs = ends[0] + np.linspace(0.0, 1.0, n)[:, None] * (ends[1] - ends[0])
    depth = view_image(view, "depth")
    x = studs[:, 0] * view["px_per_stud"] - 0.5
    y = depth.shape[0] - studs[:, 1] * view["px_per_stud"] - 0.5
    col, row = np.floor(x).astype(int), np.floor(y).astype(int)
    total, weight = np.zeros(n), np.zeros(n)
    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        c, r = col + dx, row + dy
        share = (1 - np.abs(x - c)) * (1 - np.abs(y - r))
        inside = (c >= 0) & (c < depth.shape[1]) & (r >= 0) & (r < depth.shape[0])
        value = np.where(inside, depth[np.clip(r, 0, depth.shape[0] - 1), np.clip(c, 0, depth.shape[1] - 1)], 0)
        total += share * value
        weight += share * (value > 0)
    return np.where(weight > 0, total / np.maximum(weight, 1e-12), np.nan) / DEPTH_TOP


def part_grid(view, part, key):
    part = view["parts"][part] if isinstance(part, str) else part
    crop, box, scale = view["crop_box"], part["bbox"], view["px_per_stud"]
    rows, cols = slice(box[1] - crop[1], box[3] - crop[1]), slice(box[0] - crop[0], box[2] - crop[0])
    mask = view_image(view, "parts")[rows, cols] == part["index"]
    return view_image(view, key)[rows, cols], {
        "mask": mask, "bbox": list(box),
        "x_studs": (box[0] - crop[0] + np.arange(box[2] - box[0]) + 0.5) / scale,
        "y_studs": (crop[3] - box[1] - np.arange(box[3] - box[1]) - 0.5) / scale}


def depth_grid(view, part):
    values, grid = part_grid(view, part, "depth")
    grid["depth"] = np.where(grid["mask"] & (values > 0), values / DEPTH_TOP, np.nan)
    return grid


def engraving(view, part):
    values, grid = part_grid(view, part, "engraving")
    grid["engraving"] = np.where(grid["mask"], values / DEPTH_TOP, 0.0)
    return grid


def engraving_core(view, part):
    values, grid = part_grid(view, part, "engraving_core")
    grid["core"] = grid["mask"] & (values > 0)
    return grid


def width_profile(view, part, along="up"):
    part = view["parts"][part] if isinstance(part, str) else part
    studs = part["outline_studs"]
    axis, across = (1, 0) if along == "up" else (0, 1)
    step = 1.0 / view["px_per_stud"]
    stations = np.arange(studs[:, axis].min() + step / 2, studs[:, axis].max(), step)
    a, b = studs, np.roll(studs, -1, axis=0)
    low, high = np.full(len(stations), np.nan), np.full(len(stations), np.nan)
    for i, s in enumerate(stations):
        crossing = (a[:, axis] - s) * (b[:, axis] - s) < 0
        if not crossing.any():
            continue
        t = (s - a[crossing, axis]) / (b[crossing, axis] - a[crossing, axis])
        hits = a[crossing, across] + t * (b[crossing, across] - a[crossing, across])
        low[i], high[i] = hits.min(), hits.max()
    point = np.zeros((len(stations), 2))
    point[:, axis] = stations
    point[:, across] = (low + high) / 2
    return {"along": along, "at_studs": stations, "low_studs": low, "high_studs": high, "half_studs": (high - low) / 2,
            "centre_model": studs_to_model(view, point)}


def object_hide(item):
    item.hide_render = True
    item.hide_select = True


def line_add(collection, name, kind, points, closed):
    count = len(points)
    edges = [(i, i + 1) for i in range(count - 1)] + ([(count - 1, 0)] if closed else [])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in points], edges, [])
    item = bpy.data.objects.new(name, mesh)
    item.display_type = "WIRE"
    item.color = COLOURS[kind]
    item.show_in_front = True
    object_hide(item)
    collection.objects.link(item)


def sheet_add(collection, view):
    name = "ref_%s_sheet" % view["name"]
    image = bpy.data.images.load(view["files"]["sheet"])
    image.name = name
    item = bpy.data.objects.new(name, None)
    item.empty_display_type = "IMAGE"
    item.data = image
    item.empty_display_size = max(view["size_studs"])
    item.empty_image_depth = "BACK"
    item.empty_image_side = "DOUBLE_SIDED"
    middle = studs_to_model(view, np.array(view["size_studs"]) / 2.0)
    matrix = Matrix([tuple(view[key]) for key in ("right", "up", "toward")]).transposed().to_4x4()
    matrix.translation = tuple(middle)
    item.matrix_world = matrix
    object_hide(item)
    collection.objects.link(item)


def clear():
    root = bpy.data.collections.get(COLLECTION)
    if not root:
        return 0
    removed = 0
    for item in list(root.all_objects):
        data = item.data
        bpy.data.objects.remove(item)
        removed += 1
        if data and data.users == 0:
            (bpy.data.meshes if isinstance(data, bpy.types.Mesh) else bpy.data.images).remove(data)
    for child in list(root.children_recursive):
        bpy.data.collections.remove(child)
    bpy.data.collections.remove(root)
    return removed


def show(views):
    clear()
    root = bpy.data.collections.new(COLLECTION)
    root.hide_render = True
    bpy.context.scene.collection.children.link(root)
    for view in views.values():
        collection = bpy.data.collections.new("ref_%s" % view["name"])
        root.children.link(collection)
        sheet_add(collection, view)
        for key, part in view["parts"].items():
            stem = "ref_%s_%s" % (view["name"], key)
            line_add(collection, stem + "_outline", "outline", part["outline"], True)
            for n, hole in enumerate(part["holes"], 1):
                line_add(collection, "%s_hole%d" % (stem, n), "hole", hole, True)
            seen = {"ridge": 0, "valley": 0}
            for crease in part["creases"]:
                seen[crease["kind"]] += 1
                line_add(collection, "%s_%s%d" % (stem, crease["kind"], seen[crease["kind"]]), crease["kind"],
                         crease["points"], False)
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type == "VIEW_3D":
                    space.shading.wireframe_color_type = "OBJECT"
    bpy.context.view_layer.update()
    return len(root.all_objects)


def summary_lines(views):
    lines = []
    for view in views.values():
        lines.append("%s  right %s up %s  %.3f px per stud (%s)  %.4f x %.4f studs  bottom-left corner at %s" % (
            view["name"], *view["axes"], view["px_per_stud"], view["scale_source"], *view["size_studs"],
            " ".join("%+.5f" % c for c in view["origin"])))
        if view["align"]:
            fit = view["align"]["model_needs"]
            moves = "  ".join("%s %+.5f" % (a, v) for a, v in fit["offset_studs"].items() if a not in fit["axes_not_seen"])
            lines.append("  placed by compare.json's cameras; its %s round has the model needing x%.4f, then move %s studs "
                         "to sit on this" % (view["align"]["round"], fit["scale_ratio"], moves))
        for key, part in view["parts"].items():
            kinds = [c["kind"] for c in part["creases"]]
            lines.append("  %s: outline %d points, %d holes, %d ridges, %d valleys" % (
                key, len(part["outline"]), len(part["holes"]), kinds.count("ridge"), kinds.count("valley")))
    return lines


def job_load(job):
    return load(job["trace"], job["views"], sheet_read=job["sheet_read"], known=job["known"], align=job["align"],
                plane=job["plane"], axes_file=job["axes"])


def blender_job(jobPath):
    with open(jobPath) as handle:
        job = json.load(handle)
    if job["clear"]:
        print("removed %d Reference objects" % clear())
        return
    print("%d objects in the %s collection" % (show(job_load(job)), COLLECTION))


def bridge_run(args, job):
    handle, jobPath = tempfile.mkstemp(suffix=".json", prefix="reference_job_")
    with os.fdopen(handle, "w") as out:
        json.dump(job, out)
    code = "import runpy; runpy.run_path(%r, init_globals={'REFERENCE_JOB': %r}, run_name='reference_live')" % (
        os.path.abspath(__file__), jobPath)
    done = subprocess.run([sys.executable, os.path.abspath(args.bridge or BRIDGE), "-c", code], capture_output=True, text=True)
    os.remove(jobPath)
    if done.returncode != 0:
        raise SystemExit("reference: Blender failed\n%s\n%s" % (done.stdout[-3000:], done.stderr[-3000:]))
    print(done.stdout, end="")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("folder", nargs="?")
    parser.add_argument("--view", action="append", metavar="VIEW=RIGHT,UP")
    parser.add_argument("--axes")
    parser.add_argument("--sheet-read")
    parser.add_argument("--known", action="append", metavar="VIEW:height|width=STUDS")
    parser.add_argument("--align")
    parser.add_argument("--plane", action="append", metavar="VIEW=STUDS")
    parser.add_argument("--live", action="store_true")
    parser.add_argument("--clear", action="store_true")
    parser.add_argument("--bridge")
    args = parser.parse_args()
    if args.clear:
        bridge_run(args, {"clear": True})
        return
    if not args.folder:
        raise SystemExit("reference: give a trace.py output folder, or --clear")
    job = {"clear": False, "trace": os.path.abspath(args.folder), "views": args.view,
           "axes": os.path.abspath(args.axes) if args.axes else None,
           "sheet_read": os.path.abspath(args.sheet_read) if args.sheet_read else None, "known": args.known,
           "align": os.path.abspath(args.align) if args.align else None,
           "plane": {name: float(studs) for name, studs in (entry.split("=") for entry in args.plane or [])}}
    try:
        views = job_load(job)
    except ValueError as error:
        raise SystemExit(str(error))
    print("\n".join(summary_lines(views)))
    if args.live:
        bridge_run(args, job)
    else:
        print("nothing loaded into Blender: add --live")


if "REFERENCE_JOB" in globals():
    blender_job(globals()["REFERENCE_JOB"])
elif __name__ == "__main__":
    main()
