"""Traces every component sheet_read.py found, so outlines are read off the sheet instead of drawn by hand: each
part's outer boundary as a closed polygon (the mask's boundary moved onto the sheet's colour edge, real corners kept
sharp and put where their two edges meet, curves followed with as few points as stay within --tolerance), its
through-holes as their own polygons (openings in the mask, and spots the depth map has black), and, where the view
has a registered depth.png, its creases: the lines inside the part where the depth's slope changes sharply (a blade's
ridge and bevel lines, a frame's chamfer), each marked ridge (stands out) or valley (set in).
Input is a sheet_read.py output folder. Writes into --out (by default the same folder): trace.json (per view, per part:
outline, holes and creases with point counts and the fit error), views/<view>/trace.svg (the same as curves, in the
view's pixels) and trace.png, the review image (each part's crop with its outline, corners as white dots, other points
as small dots, holes in cyan, creases in green or yellow, and beside it the depth with the creases).
Points are given three ways: px (sheet pixels, y down), studs (x right, y up, from the view's bottom-left corner) and
local (x right, y up, from the part's centroid; studs when the view has a scale, pixels when it has none). The scale is
sheet.json's or --known. On an upright sheet one scale serves every view; a knife sheet's views are drawn at their own
sizes, so a --known scales its own view only (side and backside share one).
The colour edge is the object's boundary: where the sheet's anti-aliased rim is half object, half background.
sheet_read.py's mask is wider, it takes in the whole rim (about 1.7 px a side on a ChatGPT sheet), so a known size is
counted in pixels between colour edges (the view's edge_box, a part's edge_box), never across the mask. compare.py
scores against the same edge through view_edge().

/opt/homebrew/anaconda3/bin/python3 modeler/tools/trace.py <sheet_read folder> [--out <dir>]
    [--known <view>:<height|width>=<studs>] [--known <view>:<part>:<height|width>=<studs>]
    [--names <view>:<n>=<name>,<n>=<name>,...] [--tolerance <px>]
"""
import argparse
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

TOLERANCE = 0.75
MIN_HOLE_AREA = 12.0
EDGE_SIGMA = 1.0
EDGE_PAD = 8
EDGE_BASE_SMOOTH = 1.5
EDGE_SEARCH = (3.0, -6.0)
EDGE_STEP = 0.25
EDGE_MIN = 4.0
EDGE_SHARE = 0.15
EDGE_MEDIAN = 5
EDGE_SMOOTH = 1.0
CORNER_ARM = (4.0, 7.0)
CORNER_ARM_SHARE = 0.02
CORNER_ANGLE = 30.0
CORNER_OVER_NEIGHBOURS = 1.7
CORNER_SMOOTH = 0.8
CORNER_MIN_LOOP = 80.0
CORNER_REACH = 2.5
CORNER_FIT_SKIP = 1.5
CORNER_FIT_MIN = 4
CURVE_SMOOTH = 2.0
CURVE_SMOOTH_FROM = 5.0
CREASE_SIGMA = 1.6
CREASE_INSET = 3
CREASE_HALF = 3.0
CREASE_STRONG = 1.6
CREASE_WEAK = 0.8
CREASE_MIN_LENGTH = (10.0, 0.07)
CREASE_TOLERANCE = 0.75
SHARED_SCALE = [{"side", "backside"}]
TILE_LONG = 1100
TILE_ZOOM = (2.0, 9.0)
TILE_PAD = 6
SHEET_WIDTH = 2600
OUTLINE = (255, 0, 220)
CORNER = (255, 255, 255)
HOLE = (0, 235, 255)
RIDGE = (60, 255, 60)
VALLEY = (255, 225, 0)
PANEL = (16, 18, 24)
FONTS = ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc",
         "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]


def font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def loops_of(mask):
    padded = np.pad(mask, 1)
    edges = {}
    for dy, dx, start, end in ((-1, 0, (0, 0), (1, 0)), (0, 1, (1, 0), (1, 1)),
                               (1, 0, (1, 1), (0, 1)), (0, -1, (0, 1), (0, 0))):
        open_side = padded[1:-1, 1:-1] & ~padded[1 + dy:padded.shape[0] - 1 + dy, 1 + dx:padded.shape[1] - 1 + dx]
        for y, x in zip(*np.nonzero(open_side)):
            edges.setdefault((x + start[0], y + start[1]), []).append((x + end[0], y + end[1]))
    loops = []
    while edges:
        first = next(iter(edges))
        point, came = first, None
        corners = [first]
        while True:
            options = edges[point]
            pick = 0
            if len(options) > 1 and came is not None:
                turns = [came[0] * (o[1] - point[1]) - came[1] * (o[0] - point[0]) for o in options]
                pick = int(np.argmax(turns))
            following = options.pop(pick)
            if not options:
                del edges[point]
            came = (following[0] - point[0], following[1] - point[1])
            point = following
            if point == first:
                break
            corners.append(point)
        corners = np.array(corners, dtype=float)
        loops.append((corners + np.roll(corners, -1, axis=0)) / 2.0)
    return loops


def loop_area(points):
    x, y = points[:, 0], points[:, 1]
    return 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))


def loop_centroid(points):
    x, y = points[:, 0], points[:, 1]
    cross = x * np.roll(y, -1) - np.roll(x, -1) * y
    area = 0.5 * cross.sum()
    return (float(((x + np.roll(x, -1)) * cross).sum() / (6 * area)),
            float(((y + np.roll(y, -1)) * cross).sum() / (6 * area)), float(area))


def arc_lengths(points, closed):
    steps = np.linalg.norm(np.diff(points, axis=0, append=points[:1] if closed else points[-1:]), axis=1)
    return np.concatenate([[0.0], np.cumsum(steps)])


def edge_strength(rgb):
    smooth = ndi.gaussian_filter(rgb, (EDGE_SIGMA, EDGE_SIGMA, 0))
    gy, gx = np.gradient(smooth, axis=(0, 1))
    return np.sqrt((gx ** 2 + gy ** 2).sum(axis=2))


def resample(points, spacing=1.0):
    lengths = arc_lengths(points, True)
    count = max(int(round(lengths[-1] / spacing)), 8)
    at = np.linspace(0.0, lengths[-1], count, endpoint=False)
    closed = np.vstack([points, points[:1]])
    return np.stack([np.interp(at, lengths, closed[:, 0]), np.interp(at, lengths, closed[:, 1])], axis=1)


def edge_snap(loop, strength):
    base = resample(ndi.gaussian_filter1d(loop, EDGE_BASE_SMOOTH, axis=0, mode="wrap"))
    tangent = np.roll(base, -2, axis=0) - np.roll(base, 2, axis=0)
    tangent /= np.maximum(np.linalg.norm(tangent, axis=1, keepdims=True), 1e-9)
    normal = np.stack([tangent[:, 1], -tangent[:, 0]], axis=1)
    reach = np.arange(EDGE_SEARCH[0], EDGE_SEARCH[1] - 1e-6, -EDGE_STEP)
    at = base[:, None, :] + reach[None, :, None] * normal[:, None, :]
    profile = ndi.map_coordinates(strength, [at[..., 1] - 0.5 + EDGE_PAD, at[..., 0] - 0.5 + EDGE_PAD], order=1,
                                  mode="nearest")
    floor = np.maximum(EDGE_MIN, EDGE_SHARE * profile.max(axis=1, keepdims=True))
    peak = (profile[:, 1:-1] >= profile[:, :-2]) & (profile[:, 1:-1] > profile[:, 2:]) & (profile[:, 1:-1] >= floor)
    found = peak.any(axis=1)
    if found.sum() < 4:
        return base, 0.0, 0.0
    first = np.argmax(peak, axis=1) + 1
    rows = np.arange(len(base))
    a, b, c = profile[rows, first - 1], profile[rows, first], profile[rows, first + 1]
    offset = reach[first] - EDGE_STEP * 0.5 * (a - c) / np.minimum(a - 2 * b + c, -1e-9)
    offset = np.interp(rows, rows[found], offset[found], period=len(base))
    offset = ndi.median_filter(offset, EDGE_MEDIAN, mode="wrap")
    offset = ndi.gaussian_filter1d(offset, EDGE_SMOOTH, mode="wrap")
    return resample(base + offset[:, None] * normal), float(offset.mean()), float(1.0 - found.mean())


def view_strength(folder, view, background):
    crop = Image.open(os.path.join(folder, view["files"]["sheet"])).convert("RGB")
    padded = Image.new("RGB", (crop.width + 2 * EDGE_PAD, crop.height + 2 * EDGE_PAD), tuple(background))
    padded.paste(crop, (EDGE_PAD, EDGE_PAD))
    return edge_strength(np.asarray(padded).astype(np.float64))


def loops_box(loops):
    points = np.vstack(loops)
    return [float(points[:, 0].min()), float(points[:, 1].min()), float(points[:, 0].max()), float(points[:, 1].max())]


def view_edge(folder, view, background):
    mask = np.asarray(Image.open(os.path.join(folder, view["files"]["mask"]))) > 0
    strength = view_strength(folder, view, background)
    origin = np.array(view["crop_box"][:2], dtype=float)
    solid, open_ = [], []
    for loop in loops_of(mask):
        area = loop_area(loop)
        if abs(area) < MIN_HOLE_AREA:
            continue
        (solid if area > 0 else open_).append(edge_snap(loop, strength)[0] + origin)
    return {"solid": solid, "open": open_, "box": loops_box(solid)}


def corners_find(points):
    count = len(points)
    perimeter = arc_lengths(points, True)[-1]
    arm = int(round(min(max(perimeter * CORNER_ARM_SHARE, CORNER_ARM[0]), CORNER_ARM[1])))
    if perimeter < CORNER_MIN_LOOP:
        return []
    smooth = ndi.gaussian_filter1d(points, CORNER_SMOOTH, axis=0, mode="wrap")
    before = smooth - np.roll(smooth, arm, axis=0)
    after = np.roll(smooth, -arm, axis=0) - smooth
    turn = np.degrees(np.abs(np.arctan2(before[:, 0] * after[:, 1] - before[:, 1] * after[:, 0],
                                        (before * after).sum(axis=1))))
    peak = turn == ndi.maximum_filter1d(turn, 2 * arm + 1, mode="wrap")
    around = np.minimum(np.roll(turn, 2 * arm), np.roll(turn, -2 * arm))
    found = np.nonzero(peak & (turn >= CORNER_ANGLE) & (turn >= CORNER_OVER_NEIGHBOURS * around))[0]
    kept = []
    for index in found:
        if kept and index - kept[-1] <= arm:
            continue
        kept.append(int(index))
    if len(kept) > 1 and kept[0] + count - kept[-1] <= arm:
        kept.pop()
    return kept


def chord_distance(points, a, b):
    span = b - a
    length = math.hypot(span[0], span[1])
    if length < 1e-9:
        return np.linalg.norm(points - a, axis=1)
    return np.abs(span[0] * (points[:, 1] - a[1]) - span[1] * (points[:, 0] - a[0])) / length


def run_simplify(points, tolerance):
    keep = np.zeros(len(points), dtype=bool)
    keep[[0, -1]] = True
    stack = [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        distance = chord_distance(points[a + 1:b], points[a], points[b])
        worst = int(np.argmax(distance))
        if distance[worst] <= tolerance:
            continue
        keep[a + 1 + worst] = True
        stack += [(a, a + 1 + worst), (a + 1 + worst, b)]
    return np.nonzero(keep)[0]


def line_fit(points):
    centre = points.mean(axis=0)
    _, _, axes = np.linalg.svd(points - centre)
    return centre, axes[0]


def lines_meet(a, b):
    (p, d), (q, e) = a, b
    cross = d[0] * e[1] - d[1] * e[0]
    if abs(cross) < 0.2:
        return None
    t = ((q[0] - p[0]) * e[1] - (q[1] - p[1]) * e[0]) / cross
    return p + t * d


def edge_points(points, lengths, start, end):
    count = len(points)
    indices = np.arange(start, end + 1 if end > start else end + count + 1) % count
    along = (lengths[indices] - lengths[start]) % lengths[-1]
    total = along[-1]
    inner = (along >= CORNER_FIT_SKIP) & (along <= total - CORNER_FIT_SKIP)
    return points[indices[inner]]


def segments_distance(points, polygon, closed):
    a = polygon
    b = np.roll(polygon, -1, axis=0) if closed else polygon[1:]
    a = a if closed else a[:-1]
    span = b - a
    square = np.maximum((span ** 2).sum(axis=1), 1e-12)
    offset = points[:, None, :] - a[None, :, :]
    t = np.clip((offset * span[None]).sum(axis=2) / square[None], 0.0, 1.0)
    nearest = a[None] + t[..., None] * span[None]
    return np.sqrt(((points[:, None, :] - nearest) ** 2).sum(axis=2)).min(axis=1)


def loop_trace(points, tolerance):
    count = len(points)
    corners = corners_find(points)
    if corners:
        start = corners[0]
    else:
        centre = points.mean(axis=0)
        start = int(np.argmax(((points - centre) ** 2).sum(axis=1)))
    rolled = np.roll(points, -start, axis=0)
    marks = sorted({(c - start) % count for c in corners} | {0})
    if len(marks) == 1:
        marks.append(int(np.argmax(((rolled - rolled[0]) ** 2).sum(axis=1))))
    soft = rolled
    if corners:
        index = np.arange(count)
        fromCorner = np.min([np.minimum((index - m) % count, (m - index) % count) for m in marks], axis=0)
        blend = np.clip(fromCorner / CURVE_SMOOTH_FROM, 0.0, 1.0)[:, None]
        soft = blend * ndi.gaussian_filter1d(rolled, CURVE_SMOOTH, axis=0, mode="wrap") + (1 - blend) * rolled
    elif count > 8 * CURVE_SMOOTH:
        soft = ndi.gaussian_filter1d(rolled, CURVE_SMOOTH, axis=0, mode="wrap")
    marks.append(count)
    closedRun = np.vstack([soft, soft[:1]])
    kept = []
    for a, b in zip(marks[:-1], marks[1:]):
        kept += [a + int(i) for i in run_simplify(closedRun[a:b + 1], tolerance)[:-1]]
    fixed = set(marks)
    i = 1
    while i < len(kept) and len(kept) > 4:
        before, after = kept[i - 1], kept[i + 1] if i + 1 < len(kept) else count
        if kept[i] in fixed or chord_distance(closedRun[before + 1:after], closedRun[before], closedRun[after]).max() > tolerance:
            i += 1
            continue
        kept.pop(i)
    isCorner = np.array([(k + start) % count in corners for k in kept])
    vertices = rolled[kept].copy()
    lengths = arc_lengths(rolled, True)
    total = len(kept)
    for i in np.nonzero(isCorner)[0]:
        sides = [edge_points(rolled, lengths, kept[i - 1], kept[i]),
                 edge_points(rolled, lengths, kept[i], kept[(i + 1) % total])]
        if min(len(s) for s in sides) < CORNER_FIT_MIN:
            continue
        meet = lines_meet(line_fit(sides[0]), line_fit(sides[1]))
        if meet is None or np.linalg.norm(meet - vertices[i]) > CORNER_REACH:
            continue
        vertices[i] = meet
    error = segments_distance(points, vertices, True)
    return vertices, isCorner, float(error.max()), float(error.mean())


def thin(mask):
    image = np.pad(mask, 1).astype(np.uint8)
    while True:
        changed = False
        for step in (0, 1):
            p2, p3, p4 = image[:-2, 1:-1], image[:-2, 2:], image[1:-1, 2:]
            p5, p6, p7 = image[2:, 2:], image[2:, 1:-1], image[2:, :-2]
            p8, p9 = image[1:-1, :-2], image[:-2, :-2]
            ring = [p2, p3, p4, p5, p6, p7, p8, p9]
            neighbours = sum(ring)
            crossings = sum((ring[i] == 0) & (ring[(i + 1) % 8] == 1) for i in range(8))
            first = (p2 * p4 * p6 == 0) & (p4 * p6 * p8 == 0) if step == 0 else (p2 * p4 * p8 == 0) & (p2 * p6 * p8 == 0)
            drop = (image[1:-1, 1:-1] == 1) & (neighbours >= 2) & (neighbours <= 6) & (crossings == 1) & first
            if drop.any():
                image[1:-1, 1:-1][drop] = 0
                changed = True
        if not changed:
            return image[1:-1, 1:-1].astype(bool)


def paths_of(lines):
    image = np.pad(lines, 1).astype(np.uint8)
    ring = [image[:-2, 1:-1], image[:-2, 2:], image[1:-1, 2:], image[2:, 2:], image[2:, 1:-1], image[2:, :-2],
            image[1:-1, :-2], image[:-2, :-2]]
    crossings = sum((ring[i] == 0) & (ring[(i + 1) % 8] == 1) for i in range(8))
    simple = lines & (crossings <= 2)
    labels, count = ndi.label(simple, structure=np.ones((3, 3)))
    paths = []
    for index, box in enumerate(ndi.find_objects(labels), start=1):
        cells = {(int(y) + box[0].start, int(x) + box[1].start) for y, x in zip(*np.nonzero(labels[box] == index))}
        if len(cells) < 3:
            continue
        around = lambda c: [(c[0] + dy, c[1] + dx) for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1),
                                                                 (-1, 1), (-1, -1)) if (c[0] + dy, c[1] + dx) in cells]
        ends = [c for c in cells if len(around(c)) == 1]
        cell = ends[0] if ends else next(iter(cells))
        path = [cell]
        cells.discard(cell)
        while True:
            options = around(cell)
            if not options:
                break
            cell = options[0]
            cells.discard(cell)
            path.append(cell)
        paths.append(path)
    return paths


def creases_find(depth, part, tolerance):
    inside = part & (depth > 0)
    weight = ndi.gaussian_filter(inside.astype(np.float64), CREASE_SIGMA)
    smooth = ndi.gaussian_filter(np.where(inside, depth, 0.0), CREASE_SIGMA) / np.maximum(weight, 1e-6)
    nearest = ndi.distance_transform_edt(weight < 0.3, return_distances=False, return_indices=True)
    smooth = smooth[nearest[0], nearest[1]]
    core = ndi.binary_erosion(inside, iterations=CREASE_INSET)
    gy, gx = np.gradient(smooth)
    gyy, gyx = np.gradient(gy)
    gxy, gxx = np.gradient(gx)
    mixed = (gxy + gyx) / 2.0
    half = np.sqrt(((gxx - gyy) / 2.0) ** 2 + mixed ** 2)
    mean = (gxx + gyy) / 2.0
    bend = np.where(np.abs(mean + half) >= np.abs(mean - half), mean + half, mean - half)
    angle = 0.5 * np.arctan2(2 * mixed, gxx - gyy) + np.where(bend == mean + half, 0.0, math.pi / 2)
    nx, ny = np.cos(angle), np.sin(angle)
    ys, xs = np.mgrid[0:depth.shape[0], 0:depth.shape[1]].astype(np.float64)
    sample = lambda field, reach: ndi.map_coordinates(field, [ys + ny * reach, xs + nx * reach], order=1, mode="nearest")
    strength = np.abs(bend)
    ahead, behind = sample(strength, 1.0), sample(strength, -1.0)
    crest = core & (strength >= ahead) & (strength >= behind)
    change = np.abs((sample(gx, CREASE_HALF) - sample(gx, -CREASE_HALF)) * nx +
                    (sample(gy, CREASE_HALF) - sample(gy, -CREASE_HALF)) * ny)
    weak = crest & (change >= CREASE_WEAK)
    labels, _ = ndi.label(weak, structure=np.ones((3, 3)))
    strongLabels = np.unique(labels[weak & (change >= CREASE_STRONG)])
    lines = thin(np.isin(labels, strongLabels[strongLabels > 0]))
    shift = np.clip(0.5 * (behind - ahead) / np.minimum(ahead + behind - 2 * strength, -1e-9), -0.5, 0.5)
    diagonal = math.hypot(*[s.stop - s.start for s in ndi.find_objects(part.astype(np.uint8))[0]])
    shortest = max(CREASE_MIN_LENGTH[0], CREASE_MIN_LENGTH[1] * diagonal)
    creases = []
    for path in paths_of(lines):
        rows, cols = np.array([c[0] for c in path]), np.array([c[1] for c in path])
        points = np.stack([cols + 0.5 + shift[rows, cols] * nx[rows, cols],
                           rows + 0.5 + shift[rows, cols] * ny[rows, cols]], axis=1)
        if len(points) > 4:
            points[1:-1] = ndi.gaussian_filter1d(points, 1.0, axis=0, mode="nearest")[1:-1]
        length = float(arc_lengths(points, False)[-1])
        if length < shortest:
            continue
        kept = points[run_simplify(points, tolerance)]
        creases.append({"points": kept, "length": length, "kind": "valley" if np.median(bend[rows, cols]) > 0 else "ridge",
                        "slope_change": float(np.median(change[rows, cols])),
                        "error": float(segments_distance(points, kept, False).max())})
    creases.sort(key=lambda c: -c["length"])
    return creases


def names_read(entries, views):
    names = {}
    for entry in entries or []:
        view = None
        for item in entry.split(","):
            target, name = item.split("=")
            if ":" in target:
                view, target = target.split(":")
            if view not in views or int(target) not in views[view]:
                raise SystemExit("--names %s: no component %s in view '%s'" % (item, target, view))
            names[(view, int(target))] = name
    return names


def box_side(box, side):
    return box[3] - box[1] if side == "height" else box[2] - box[0]


def scales_read(sheet, known, names, edges, traced):
    views = {v["name"]: v for v in sheet["views"]}
    used = [{"view": u["view"], "side": u["side"], "pixels": round(box_side(edges[u["view"]], u["side"]), 2),
             "studs": u["studs"], "px_per_stud": round(box_side(edges[u["view"]], u["side"]) / u["studs"], 3)}
            for u in (sheet.get("scale") or {}).get("from", [])]
    for entry in known or []:
        target, studs = entry.split("=")
        fields = target.split(":")
        if len(fields) not in (2, 3) or fields[0] not in views or fields[-1] not in ("height", "width"):
            raise SystemExit("--known %s: expected <view>:<height|width>=<studs> or <view>:<part>:<height|width>=<studs> "
                             "(views: %s)" % (entry, ", ".join(views)))
        side = fields[-1]
        box = edges[fields[0]]
        if len(fields) == 3:
            parts = [p for p in traced[fields[0]] if fields[1] in (str(p["index"]), p["name"], "part%d" % p["index"])]
            if not parts:
                raise SystemExit("--known %s: view '%s' has no part '%s'" % (entry, fields[0], fields[1]))
            box = parts[0]["edge_box"]
        pixels = round(box_side(box, side), 2)
        used.append({"view": fields[0], "side": side, "pixels": pixels, "studs": float(studs),
                     "px_per_stud": round(pixels / float(studs), 3), **({"part": fields[1]} if len(fields) == 3 else {})})
    scales = {}
    for name in views:
        group = next((g for g in SHARED_SCALE if name in g), {name})
        own = [u["px_per_stud"] for u in used if sheet["layout"] == "upright" or u["view"] in group]
        scales[name] = float(np.mean(own)) if own else None
    return scales, used


def points_out(points, box, centroid, scale):
    px = [[round(float(x), 2), round(float(y), 2)] for x, y in points]
    unit = scale or 1.0
    digits = 4 if scale else 2
    out = {"px": px, "local": [[round((x - centroid[0]) / unit, digits), round((centroid[1] - y) / unit, digits)]
                               for x, y in points]}
    if scale:
        out["studs"] = [[round((x - box[0]) / scale, 4), round((box[3] - y) / scale, 4)] for x, y in points]
    return out


def holes_of(mask, depth):
    filled = ndi.binary_fill_holes(mask)
    loops = [(loop, "sheet") for loop in loops_of(mask) if loop_area(loop) <= -MIN_HOLE_AREA]
    if depth is None:
        return loops
    inner = ndi.binary_erosion(filled)
    seen = filled & ~mask
    labels, count = ndi.label(filled & (depth == 0))
    for index in range(1, count + 1):
        region = labels == index
        if region.sum() < MIN_HOLE_AREA or (region & (seen | ~inner)).any():
            continue
        loops.append((max(loops_of(region), key=loop_area)[::-1], "depth"))
    return loops


def view_trace(folder, view, names, background, tolerance):
    box = view["crop_box"]
    origin = np.array(box[:2], dtype=float)
    labels = np.asarray(Image.open(os.path.join(folder, view["files"]["parts"])))
    strength = view_strength(folder, view, background)
    depth = None
    if view["files"].get("depth"):
        depth = np.asarray(Image.open(os.path.join(folder, view["files"]["depth"]))).astype(np.float64) / 257.0
    parts = []
    for component in view["components"]:
        index = component["index"]
        mask = labels == index
        if not mask.any():
            continue
        outer, moved, unsure = edge_snap(max(loops_of(mask), key=loop_area), strength)
        outer += origin
        vertices, isCorner, worst, mean = loop_trace(outer, tolerance)
        cx, cy, area = loop_centroid(outer)
        holes = []
        for loop, source in holes_of(mask, depth):
            loop = edge_snap(loop, strength)[0][::-1] + origin
            hx, hy, holeArea = loop_centroid(loop)
            if holeArea < MIN_HOLE_AREA or holeArea >= area:
                continue
            cx, cy = (cx * area - hx * holeArea) / (area - holeArea), (cy * area - hy * holeArea) / (area - holeArea)
            area -= holeArea
            hv, hc, hw, hm = loop_trace(loop, tolerance)
            holes.append({"vertices": hv, "corner": hc, "max_error_px": hw, "mean_error_px": hm, "area_px": holeArea,
                          "centre": (hx, hy), "source": source})
        holes.sort(key=lambda h: (h["centre"][1], h["centre"][0]))
        creases = creases_find(depth, mask, CREASE_TOLERANCE) if depth is not None else None
        for crease in creases or []:
            crease["points"] = crease["points"] + origin
        parts.append({"index": index, "name": names.get((view["name"], index), "part%d" % index), "bbox": component["bbox"],
                      "centroid": (cx, cy), "area_px": area, "vertices": vertices, "corner": isCorner,
                      "max_error_px": worst, "mean_error_px": mean, "holes": holes, "creases": creases,
                      "moved_from_mask_px": moved, "edge_unsure": unsure, "edge_box": loops_box([vertices])})
    return parts


def part_json(part, box, scale):
    centroid = part["centroid"]
    loop = lambda vertices, corner, worst, mean: {
        "points": len(vertices), "corners": int(corner.sum()), "max_error_px": round(worst, 3),
        "mean_error_px": round(mean, 3), "corner_index": [int(i) for i in np.nonzero(corner)[0]],
        **points_out(vertices, box, centroid, scale)}
    out = {"index": part["index"], "name": part["name"], "bbox": part["bbox"],
           "edge_box": [round(v, 2) for v in part["edge_box"]],
           "centroid_px": [round(centroid[0], 2), round(centroid[1], 2)], "area_px": round(part["area_px"], 1),
           "moved_from_mask_px": round(part["moved_from_mask_px"], 2), "edge_unsure": round(part["edge_unsure"], 3),
           "outline": loop(part["vertices"], part["corner"], part["max_error_px"], part["mean_error_px"]),
           "holes": [{**loop(h["vertices"], h["corner"], h["max_error_px"], h["mean_error_px"]),
                      "area_px": round(h["area_px"], 1), "source": h["source"], "centre_px": [round(h["centre"][0], 2), round(h["centre"][1], 2)]}
                     for h in part["holes"]],
           "creases": None if part["creases"] is None else [
               {"kind": c["kind"], "points": len(c["points"]), "length_px": round(c["length"], 1),
                "slope_change": round(c["slope_change"], 2), "max_error_px": round(c["error"], 3),
                **points_out(c["points"], box, centroid, scale)} for c in part["creases"]]}
    if scale:
        out["centroid_studs"] = [round((centroid[0] - box[0]) / scale, 4), round((box[3] - centroid[1]) / scale, 4)]
        out["size_studs"] = [round(box_side(part["edge_box"], "width") / scale, 4),
                             round(box_side(part["edge_box"], "height") / scale, 4)]
    return out


def svg_write(path, view, parts):
    box = view["crop_box"]
    path_of = lambda points, close: "M " + " L ".join("%.2f %.2f" % (x - box[0], y - box[1]) for x, y in points) + \
        (" Z" if close else "")
    rows = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' %
            (box[2] - box[0], box[3] - box[1], box[2] - box[0], box[3] - box[1])]
    for part in parts:
        rows.append('<g id="%s">' % part["name"])
        rows.append('<path id="%s_outline" fill="none" stroke="#ff00dc" stroke-width="0.5" d="%s"/>' %
                    (part["name"], path_of(part["vertices"], True)))
        for i, hole in enumerate(part["holes"], start=1):
            rows.append('<path id="%s_hole%d" fill="none" stroke="#00ebff" stroke-width="0.5" d="%s"/>' %
                        (part["name"], i, path_of(hole["vertices"], True)))
        for i, crease in enumerate(part["creases"] or [], start=1):
            rows.append('<path id="%s_%s%d" fill="none" stroke="%s" stroke-width="0.5" d="%s"/>' %
                        (part["name"], crease["kind"], i, "#3cff3c" if crease["kind"] == "ridge" else "#ffe100",
                         path_of(crease["points"], False)))
        rows.append("</g>")
    rows.append("</svg>")
    with open(path, "w") as handle:
        handle.write("\n".join(rows) + "\n")


def tile_draw(image, part, zoom, corner, withOutline):
    x0, y0 = part["bbox"][0] - TILE_PAD, part["bbox"][1] - TILE_PAD
    place = lambda points: [((x - x0) * zoom, (y - y0) * zoom) for x, y in points]
    draw = ImageDraw.Draw(image)
    width = 2 if zoom >= 3 else 1
    dot = max(2.0, min(zoom, 5.0))
    for crease in part["creases"] or []:
        draw.line(place(crease["points"]), fill=RIDGE if crease["kind"] == "ridge" else VALLEY, width=width + 1)
    if not withOutline:
        return
    loops = [(part["vertices"], part["corner"], OUTLINE)] + [(h["vertices"], h["corner"], HOLE) for h in part["holes"]]
    for vertices, isCorner, colour in loops:
        placed = place(vertices)
        draw.line(placed + placed[:1], fill=colour, width=width)
        for (x, y), sharp in zip(placed, isCorner):
            if sharp:
                draw.ellipse((x - dot - 1, y - dot - 1, x + dot + 1, y + dot + 1), fill=(0, 0, 0))
                draw.ellipse((x - dot, y - dot, x + dot, y + dot), fill=corner)
            else:
                draw.ellipse((x - dot / 2, y - dot / 2, x + dot / 2, y + dot / 2), fill=colour, outline=(0, 0, 0))


def crop_tile(source, part, zoom, size):
    x0, y0 = part["bbox"][0] - TILE_PAD, part["bbox"][1] - TILE_PAD
    box = (x0, y0, part["bbox"][2] + TILE_PAD, part["bbox"][3] + TILE_PAD)
    return source.crop(box).resize(size, Image.NEAREST if zoom >= 4 else Image.BICUBIC)


def review_draw(folder, sheet, traced, scales, path):
    face, small = font(22), font(15)
    sheetImage = Image.open(sheet["sheet"]).convert("RGB") if os.path.exists(sheet["sheet"]) else None
    depthImage = None
    if sheet["files"].get("depth"):
        depthImage = Image.open(os.path.join(folder, sheet["files"]["depth"])).point(lambda v: v / 257).convert("RGB")
    tiles = []
    for view, parts in traced:
        heading = True
        for part in parts:
            w = part["bbox"][2] - part["bbox"][0] + 2 * TILE_PAD
            h = part["bbox"][3] - part["bbox"][1] + 2 * TILE_PAD
            zoom = min(max(TILE_LONG / max(w, h), TILE_ZOOM[0]), TILE_ZOOM[1])
            size = (int(round(w * zoom)), int(round(h * zoom)))
            source = sheetImage
            if source is None:
                source = Image.new("RGB", tuple(sheet["size"]), (90, 90, 90))
                viewImage = Image.open(os.path.join(folder, view["files"]["sheet"])).convert("RGB")
                source.paste(viewImage, tuple(view["crop_box"][:2]))
            panes = [crop_tile(source, part, zoom, size)]
            tile_draw(panes[0], part, zoom, CORNER, True)
            if part["creases"] is not None and depthImage is not None:
                panes.append(crop_tile(depthImage, part, zoom, size))
                tile_draw(panes[1], part, zoom, CORNER, False)
            text = ["%s:%s" % (view["name"], part["name"]),
                    "%d pts, %d corners" % (len(part["vertices"]), int(part["corner"].sum())),
                    "max err %.2f px" % part["max_error_px"],
                    "%d hole(s)%s" % (len(part["holes"]), "".join(", %d pts" % len(h["vertices"]) for h in part["holes"][:3])),
                    "no depth: no creases" if part["creases"] is None else "%d crease(s), %d ridge" % (
                        len(part["creases"]), sum(c["kind"] == "ridge" for c in part["creases"]))]
            if scales[view["name"]]:
                scale = scales[view["name"]]
                text.append("%.3f x %.3f studs" % (box_side(part["edge_box"], "width") / scale,
                                                   box_side(part["edge_box"], "height") / scale))
            gap = 4
            wide = max(sum(p.width for p in panes) + gap * (len(panes) - 1), 230)
            tile = Image.new("RGB", (wide, size[1] + 20 * len(text) + 12), PANEL)
            x = 0
            for pane in panes:
                tile.paste(pane, (x, 0))
                x += pane.width + gap
            draw = ImageDraw.Draw(tile)
            for i, line in enumerate(text):
                draw.text((4, size[1] + 6 + 20 * i), line, fill=(255, 255, 255) if i == 0 else (190, 196, 210), font=small)
            tiles.append((view["name"] if heading else None, tile))
            heading = False
    rows, row, x = [], [], 0
    for heading, tile in tiles:
        if row and (heading or x + tile.width > SHEET_WIDTH):
            rows.append(row)
            row, x = [], 0
        row.append((heading, tile))
        x += tile.width + 16
    rows.append(row)
    legendHeight = 64
    width = max(max(sum(t.width + 16 for _, t in r) for r in rows) + 16, 1500)
    height = legendHeight + sum(max(t.height for _, t in r) + (56 if r[0][0] else 16) for r in rows) + 16
    canvas = Image.new("RGB", (width, height), (34, 37, 46))
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 8), "%s   trace" % os.path.basename(sheet["sheet"]), fill=(255, 255, 255), font=face)
    x = 16
    for colour, label in ((OUTLINE, "outline + curve points"), (CORNER, "corner (dot)"), (HOLE, "hole"),
                          (RIDGE, "crease: ridge"), (VALLEY, "crease: valley")):
        draw.rectangle((x, 40, x + 22, 54), fill=colour)
        draw.text((x + 28, 38), label, fill=(210, 214, 226), font=small)
        x += 44 + int(draw.textlength(label, font=small))
    y = legendHeight
    for row in rows:
        if row[0][0]:
            name = row[0][0]
            scale = scales[name]
            note = "%.1f px per stud" % scale if scale else "no scale: pixels only"
            draw.text((16, y + 14), "%s   %s" % (name, note), fill=(255, 255, 255), font=face)
            y += 40
        x = 16
        for _, tile in row:
            canvas.paste(tile, (x, y + 16))
            x += tile.width + 16
        y += max(t.height for _, t in row) + 16
    canvas.save(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("folder")
    parser.add_argument("--out")
    parser.add_argument("--known", action="append", metavar="VIEW[:PART]:height|width=STUDS")
    parser.add_argument("--names", action="append", metavar="VIEW:N=NAME,N=NAME")
    parser.add_argument("--tolerance", type=float, default=TOLERANCE)
    args = parser.parse_args()
    folder = os.path.abspath(args.folder)
    outDir = os.path.abspath(args.out) if args.out else folder
    with open(os.path.join(folder, "sheet.json")) as handle:
        sheet = json.load(handle)
    names = names_read(args.names, {v["name"]: {c["index"] for c in v["components"]} for v in sheet["views"]})
    background = sheet["background"]["rgb"]
    traced = [(view, view_trace(folder, view, names, background, args.tolerance)) for view in sheet["views"]]
    edges = {view["name"]: loops_box([part["vertices"] for part in parts]) for view, parts in traced}
    scales, scaleFrom = scales_read(sheet, args.known, names, edges, {view["name"]: parts for view, parts in traced})
    notes = []
    result = {
        "sheet": sheet["sheet"], "sheet_read": os.path.relpath(folder, outDir), "layout": sheet["layout"],
        "tolerance_px": args.tolerance,
        "edge": "outlines, holes, edge_box and every known size are on the sheet's colour edge, where its anti-aliased "
                "rim is half object; sheet_read's mask and bbox take in the whole rim (moved_from_mask_px)",
        "sheet_read_format": "the sheet_read.py folder, relative to this file's folder",
        "points_format": {
            "px": "sheet pixels, x right, y down; a pixel covers [x, x + 1], so its centre is at x + 0.5",
            "studs": "x right, y up, from the view's bottom-left corner; only where the view has a scale",
            "local": "x right, y up, from the part's centroid (holes left out of the area); studs where the view has "
                     "a scale, pixels where it has none",
            "outline, holes": "closed, clockwise on the sheet, the last point joins the first; corner_index lists the "
                              "points that are real corners, the others follow a curve",
            "creases": "open polylines, longest first; ridge = the surface stands out along it, valley = set in; "
                       "slope_change is the depth map's grey levels per pixel the slope turns by across the line",
            "max_error_px": "the farthest the part's edge (its mask boundary moved onto the sheet's colour edge, one "
                            "point per pixel) lies from the traced polygon",
            "moved_from_mask_px": "how far, on average, the edge sits from sheet_read's mask boundary; negative = inside",
            "edge_box": "[x0, y0, x1, y1] in sheet pixels, the extent of a part's outline and of all of a view's "
                        "outlines; size_studs and every --known count these pixels",
            "edge_unsure": "the share of the boundary with no clear colour edge, bridged from its neighbours",
            "holes.source": "sheet = an opening in sheet_read's mask; depth = black in the depth map only",
        },
        "scale_from": scaleFrom, "notes": notes, "views": [],
    }
    for view, parts in traced:
        name = view["name"]
        folderOut = os.path.join(outDir, "views", name)
        os.makedirs(folderOut, exist_ok=True)
        svg_write(os.path.join(folderOut, "trace.svg"), view, parts)
        scale = scales[name]
        if not view["files"].get("depth"):
            notes.append("%s: no depth map, creases skipped" % name)
        if not scale:
            notes.append("%s: no scale, pixels only" % name)
        result["views"].append({"name": name, "crop_box": view["crop_box"], "edge_box": [round(v, 2) for v in edges[name]],
                                "px_per_stud": round(scale, 3) if scale else None,
                                "local_units": "studs" if scale else "px", "has_depth": bool(view["files"].get("depth")),
                                "svg": os.path.join("views", name, "trace.svg"),
                                "parts": [part_json(part, view["crop_box"], scale) for part in parts]})
    with open(os.path.join(outDir, "trace.json"), "w") as handle:
        json.dump(result, handle, indent=1)
    review_draw(folder, sheet, traced, scales, os.path.join(outDir, "trace.png"))

    for view, parts in traced:
        scale = scales[view["name"]]
        print("%s  %s" % (view["name"], "%.1f px per stud" % scale if scale else "no scale"))
        for part in parts:
            creases = "no depth" if part["creases"] is None else "%d creases" % len(part["creases"])
            print("  %-14s %3d points  %2d corners  max error %.2f px  %d holes  %s" % (
                part["name"], len(part["vertices"]), int(part["corner"].sum()), part["max_error_px"], len(part["holes"]),
                creases))
    for note in notes:
        print("note: " + note)
    print(os.path.join(outDir, "trace.png"))


if __name__ == "__main__":
    main()
