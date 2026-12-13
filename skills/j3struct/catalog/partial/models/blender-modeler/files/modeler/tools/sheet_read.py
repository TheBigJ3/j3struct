"""Reads a reference sheet (prompts/sheet.md or prompts/knife-sheet.md) so nothing is measured by hand: the background
colour, the foreground mask, each view's box, top and bottom rows, centre and separate components, and, with a depth
map, each view's own depth shift, the outline IoU before and after it, and the red-to-yellow engraving pixels.
Writes into --out (by default next to the sheet): sheet.json; sheet_read.png, the review image (row 1 the views and
parts found, row 2 the mask on dark blue, with a depth map row 3 the cleaned depth and row 4 the engraving zoomed);
views/<view>/ with sheet.png, mask.png and parts.png (0 background, n = component n) cropped to the view's box; and
with a depth map the registered depth as 16-bit greyscale: sheet_depth.png and sheet_engraving.png on the sheet's
canvas, depth.png, engraving.png and engraving_core.png per view. depth.png is the grey shape only (8-bit grey x 257,
background 0) with the engraving filled in from the surface around it; engraving.png is 0 where there is none, 1 at
the yellow surface rim up to 65535 at pure red, the deepest. Boxes are [x0, y0, x1, y1] in sheet pixels, x1 and y1
exclusive.
Views are told apart in 2D, so on a knife sheet they may reach into each other's columns as long as their pixels do
not touch: the four largest bodies are the single views, the largest part between the second and third starts the
exploded view, and every other part joins the view it is nearest to, nearest first. An upright sheet is split on its
empty columns, or by its five bodies when the columns overlap. With a depth map, faint colour that joins two parts
where the depth map has nothing (a glow between them) is cut.

/opt/homebrew/anaconda3/bin/python3 modeler/tools/sheet_read.py <sheet.png> --layout upright|knife
    [--depth <depth.png>] [--out <dir>] [--known <view>:<height|width>=<studs>]
"""
import argparse
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
from scipy.signal import fftconvolve

LAYOUTS = {
    "upright": ["front", "right", "back", "left", "threequarter"],
    "knife": ["side", "backside", "exploded", "closeup", "threequarter"],
}
LOOSE_VIEW = "exploded"
LOOSE_MARGIN = 1.3
FAINT_FACTOR = 2.0
FAINT_REACH = 2
BORDER = 12
MIN_THRESHOLD = 6.0
EDGE_FACTOR = 2.0
WEAK_RADIUS = 3
FLAT_SPREAD = 1.5
PINHOLE_AREA = 30
MIN_GAP = 2
MIN_AREA_FRACTION = 0.00003
AMBIGUOUS_GAP_RATIO = 2.0
BODY_FRACTION = 0.3
BODY_SHARE = 0.6
NECK_RATIO = 0.5
NECK_OF_VIEW = 0.015
COLOUR_SPLIT = 60.0
PART_MIN_AREA = 40
PART_MIN_REACH = 4
SPLIT_DEPTH = 4
ENGRAVING_HALO = 2
INPAINT_PASSES = 80
ZOOM_PAD = 14
DEPTH_FLOOR = 20
SEARCH = 60
FILL_RADIUS = 3
BASE_BAND = 0.3
COLOURS = [(230, 57, 70), (30, 136, 229), (67, 160, 71), (251, 140, 0), (142, 36, 170), (0, 172, 193), (109, 76, 65)]
MASK_BACKDROP = (18, 24, 58)
DEPTH_OUTLINE = (255, 0, 220)
DEPTH_FILL = (0, 230, 120)
ENGRAVING = (255, 235, 0)
ENGRAVING_CORE = (255, 0, 0)
FONTS = ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc",
         "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]


def load_rgb(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32)


def font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def box_of(mask):
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return None
    return [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]


def background_measure(rgb):
    h, w, _ = rgb.shape
    border = np.zeros((h, w), bool)
    border[:BORDER] = border[-BORDER:] = True
    border[:, :BORDER] = border[:, -BORDER:] = True
    flat = np.median(rgb[border], axis=0)
    near = np.abs(rgb - flat).max(axis=2) < 10
    ys, xs = np.nonzero(near)
    step = max(len(xs) // 200000, 1)
    ys, xs = ys[::step], xs[::step]
    basis = np.stack([np.ones(len(xs)), xs / w, ys / h], axis=1)
    coef, *_ = np.linalg.lstsq(basis, rgb[ys, xs], rcond=None)
    gy, gx = np.mgrid[0:h, 0:w]
    plane = coef[0] + (gx / w)[..., None] * coef[1] + (gy / h)[..., None] * coef[2]
    residual = np.abs(rgb - plane).max(axis=2)
    noise = float(np.std((rgb - plane)[near]))
    colour = [int(round(v)) for v in np.median(rgb[near], axis=0)]
    return {
        "rgb": colour,
        "hex": "#%02X%02X%02X" % tuple(colour),
        "noise": round(noise, 2),
        "drift_across": [round(float(v), 1) for v in coef[1]],
        "drift_down": [round(float(v), 1) for v in coef[2]],
        "threshold": round(max(MIN_THRESHOLD, 5 * noise), 1),
        "covers": round(float(near.mean()), 3),
    }, residual


def colour_mask(rgb, residual, threshold):
    strong = residual > threshold
    grey = ndi.gaussian_filter(rgb.mean(axis=2), 1.0)
    edge = np.hypot(ndi.sobel(grey, axis=0), ndi.sobel(grey, axis=1)) / 4
    sealed = ndi.binary_closing(strong | (edge > threshold / EDGE_FACTOR), structure=np.ones((3, 3)))
    weak = ndi.binary_fill_holes(sealed) & ~strong
    core = ndi.binary_erosion(weak, iterations=WEAK_RADIUS)
    labels, count = ndi.label(core)
    if not count:
        return strong, strong
    index = np.arange(1, count + 1)
    level = ndi.mean(residual, labels, index)
    spread = ndi.standard_deviation(residual, labels, index)
    keep = np.zeros(count + 1, bool)
    keep[1:] = (level > threshold / 2) | (spread > FLAT_SPREAD)
    grown = ndi.binary_dilation(keep[labels], iterations=WEAK_RADIUS) & weak
    return pinholes_fill(strong | grown), strong


def pinholes_fill(mask):
    labels, count = ndi.label(ndi.binary_fill_holes(mask) & ~mask)
    if not count:
        return mask
    small = np.zeros(count + 1, bool)
    small[1:] = ndi.sum(labels > 0, labels, np.arange(1, count + 1)) < PINHOLE_AREA
    return mask | small[labels]


def flat_regions(region, residual, threshold):
    labels, count = ndi.label(region)
    if not count:
        return region
    index = np.arange(1, count + 1)
    flat = np.zeros(count + 1, bool)
    flat[1:] = ((ndi.mean(residual, labels, index) < threshold / 2) & (ndi.standard_deviation(residual, labels, index) < FLAT_SPREAD)
                & (ndi.sum(region, labels, index) >= PINHOLE_AREA))
    return flat[labels]


def specks_drop(mask):
    labels, count = ndi.label(mask, structure=np.ones((3, 3)))
    if not count:
        return mask
    areas = ndi.sum(mask, labels, np.arange(1, count + 1))
    keep = np.zeros(count + 1, bool)
    keep[1:] = areas >= max(MIN_AREA_FRACTION * mask.size, 12)
    return keep[labels]


def column_runs(mask):
    xs = np.flatnonzero(mask.any(axis=0))
    if len(xs) == 0:
        return []
    breaks = np.flatnonzero(np.diff(xs) > MIN_GAP)
    starts = np.concatenate([[xs[0]], xs[breaks + 1]])
    ends = np.concatenate([xs[breaks], [xs[-1]]]) + 1
    return [(int(a), int(b)) for a, b in zip(starts, ends)]


def spans_split(mask, expected):
    runs = column_runs(mask)
    info = {"column_runs": len(runs), "method": "column gaps"}
    if len(runs) <= expected:
        return runs, info
    gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
    order = sorted(range(len(gaps)), key=lambda i: -gaps[i])
    kept = sorted(order[:expected - 1])
    merged = [gaps[i] for i in order[expected - 1:]]
    narrowest = min(gaps[i] for i in kept)
    info.update({
        "method": "widest %d column gaps" % (expected - 1),
        "narrowest_gap_kept": narrowest,
        "widest_gap_merged": max(merged),
        "ambiguous": narrowest < AMBIGUOUS_GAP_RATIO * max(merged),
    })
    out, start = [], runs[0][0]
    for i in kept:
        out.append((start, runs[i][1]))
        start = runs[i + 1][0]
    out.append((start, runs[-1][1]))
    return out, info


def bodies_split(mask, expected):
    labels, count = ndi.label(mask, structure=np.ones((3, 3)))
    if count < expected:
        return None
    boxes = ndi.find_objects(labels)
    areas = ndi.sum(mask, labels, np.arange(1, count + 1))
    bodies = [i for i in range(count) if areas[i] >= BODY_FRACTION * areas.max()]
    if len(bodies) != expected:
        return None
    bodies.sort(key=lambda i: boxes[i][1].start)
    owner = np.zeros(count + 1, int)
    for i in range(count):
        gaps = []
        for body in bodies:
            dx = max(boxes[body][1].start - boxes[i][1].stop, boxes[i][1].start - boxes[body][1].stop, 0)
            dy = max(boxes[body][0].start - boxes[i][0].stop, boxes[i][0].start - boxes[body][0].stop, 0)
            gaps.append(np.hypot(dx, dy))
        owner[i + 1] = int(np.argmin(gaps)) + 1
    for n, body in enumerate(bodies):
        owner[body + 1] = n + 1
    return [owner[labels] == n + 1 for n in range(expected)]


def gaps_between(labels, count):
    index = np.arange(1, count + 1)
    boxes = ndi.find_objects(labels)
    gaps = np.zeros((count, count))
    for i in range(count):
        gaps[i] = ndi.minimum(ndi.distance_transform_edt(labels != i + 1), labels, index)
    return np.minimum(gaps, gaps.T), boxes


def loose_split(mask, names):
    labels, count = ndi.label(mask, structure=np.ones((3, 3)))
    if count < len(names):
        return None, None
    gaps, boxes = gaps_between(labels, count)
    areas = ndi.sum(mask, labels, np.arange(1, count + 1))
    middle = [(box[1].start + box[1].stop) / 2 for box in boxes]
    bodies = sorted(np.argsort(-areas)[:len(names) - 1], key=lambda i: middle[i])
    slot = names.index(LOOSE_VIEW)
    left = middle[bodies[slot - 1]] if slot > 0 else -np.inf
    right = middle[bodies[slot]] if slot < len(bodies) else np.inf
    between = [i for i in range(count) if i not in bodies and left < middle[i] < right]
    if not between:
        return None, None
    seed = max(between, key=lambda i: areas[i])
    groups = [[i] for i in bodies[:slot] + [seed] + bodies[slot:]]
    reach = np.stack([gaps[group[0]] for group in groups])
    free = [i for i in range(count) if all(i != group[0] for group in groups)]
    margin, widest = np.inf, 0.0
    while free:
        nearest = reach[:, free]
        group, pick = np.unravel_index(np.argmin(nearest), nearest.shape)
        ranked = np.sort(nearest[:, pick])
        margin = min(margin, ranked[1] / max(ranked[0], 1.0))
        widest = max(widest, ranked[0])
        i = free.pop(pick)
        groups[group].append(i)
        reach[group] = np.minimum(reach[group], gaps[i])
    apart = min(gaps[a, b] for n, group in enumerate(groups) for other in groups[n + 1:] for a in group for b in other)
    info = {
        "method": "bodies and loose parts: the %d largest bodies are the single views, the largest part between "
                  "bodies %d and %d starts the %s view, and every other part joins the view it is nearest to, "
                  "nearest first" % (len(bodies), slot, slot + 1, LOOSE_VIEW),
        "components": count,
        "narrowest_gap_between_views": round(float(apart), 1),
        "widest_gap_joined": round(float(widest), 1),
        "least_margin": round(float(margin), 2) if np.isfinite(margin) else None,
        "ambiguous_parts": bool(margin < LOOSE_MARGIN),
    }
    return [np.isin(labels, [i + 1 for i in group]) for group in groups], info


def views_split(mask, names):
    expected = len(names)
    if LOOSE_VIEW in names:
        parts, info = loose_split(mask, names)
        if parts:
            info["column_runs"] = len(column_runs(mask))
            return parts, info
    spans, info = spans_split(mask, expected)
    parts = []
    for x0, x1 in spans:
        part = np.zeros_like(mask)
        part[:, x0:x1] = mask[:, x0:x1]
        parts.append(part)
    if len(parts) >= expected:
        return parts, info
    grouped = bodies_split(mask, expected)
    if not grouped:
        return parts, info
    info["method"] = "connected groups: the views overlap in the column projection, so each large body takes the " \
                     "loose parts nearest to it"
    return grouped, info


def colour_groups(colours):
    group = list(range(len(colours)))
    for i in range(len(colours)):
        for j in range(i):
            if np.linalg.norm(colours[i] - colours[j]) < COLOUR_SPLIT:
                old, new = group[i], group[j]
                group = [new if g == old else g for g in group]
    return group


def colour_at_neck(rgb, labels, core, cores, radius):
    others = np.isin(labels, [i for i in cores if i != core])
    near = (labels == core) & (ndi.distance_transform_edt(~others) < radius / NECK_RATIO + 4)
    return np.median(rgb[near if near.any() else labels == core], axis=0)


def parts_split(piece, rgb, cost, widest, depth=0):
    if depth >= SPLIT_DEPTH:
        return [piece]
    reach = ndi.distance_transform_edt(piece)
    for radius in range(1, int(min(reach.max() * NECK_RATIO, widest)) + 1):
        labels, count = ndi.label(reach > radius)
        if count < 2:
            continue
        index = np.arange(1, count + 1)
        cores = [i for i in index if ndi.maximum(reach, labels, i) >= max(radius / NECK_RATIO, PART_MIN_REACH)]
        if len(cores) < 2:
            continue
        group = colour_groups([colour_at_neck(rgb, labels, i, cores, radius) for i in cores])
        if len(set(group)) < 2:
            continue
        markers = np.zeros(piece.shape, np.int16)
        for i, g in zip(cores, group):
            markers[labels == i] = g + 1
        markers[~piece] = -1
        flooded = ndi.watershed_ift(cost, markers)
        halves = fragments_of([(flooded == g + 1) & piece for g in sorted(set(group))], piece)
        if len(halves) < 2:
            continue
        return [part for half in halves for part in parts_split(half, rgb, cost, widest, depth + 1)]
    return [piece]


def fragments_of(regions, piece):
    owner = np.zeros(piece.shape, np.int32)
    kept = 0
    for region in regions:
        labels, count = ndi.label(region, structure=np.ones((3, 3)))
        for i in range(1, count + 1):
            fragment = labels == i
            if fragment.sum() < PART_MIN_AREA:
                continue
            kept += 1
            owner[fragment] = kept
    if kept < 2:
        return []
    nearest = ndi.distance_transform_edt(owner == 0, return_distances=False, return_indices=True)
    owner = owner[nearest[0], nearest[1]]
    return [(owner == n) & piece for n in range(1, kept + 1)]


def components_of(part, rgb, cost):
    labels, count = ndi.label(part, structure=np.ones((3, 3)))
    box = box_of(part)
    widest = NECK_OF_VIEW * max(box[2] - box[0], box[3] - box[1])
    found = []
    for i, sl in enumerate(ndi.find_objects(labels), 1):
        pieces = parts_split(labels[sl] == i, rgb[sl], cost[sl], widest)
        found += [(sl, piece, len(pieces) > 1) for piece in pieces]
    found.sort(key=lambda entry: -int(entry[1].sum()))
    partsMap = np.zeros(part.shape, np.uint8)
    out = []
    for n, (sl, piece, wasSplit) in enumerate(found, 1):
        partsMap[sl][piece] = min(n, 255)
        box = box_of(piece)
        cy, cx = ndi.center_of_mass(piece)
        out.append({
            "index": n,
            "bbox": [sl[1].start + box[0], sl[0].start + box[1], sl[1].start + box[2], sl[0].start + box[3]],
            "area": int(piece.sum()),
            "centre": [round(sl[1].start + cx, 1), round(sl[0].start + cy, 1)],
            "split_from_touching_part": wasSplit,
        })
    return out, partsMap


def view_measure(name, part, strong, rgb, cost):
    box = box_of(part)
    ys, xs = np.nonzero(part)
    height = box[3] - box[1]
    base = part[box[3] - max(int(height * BASE_BAND), 2):box[3]]
    baseXs = np.flatnonzero(base.any(axis=0))
    components, partsMap = components_of(part, rgb, cost)
    return {
        "name": name,
        "bbox": box,
        "top": box[1],
        "bottom": box[3] - 1,
        "centre": [round((box[0] + box[2] - 1) / 2, 1), round((box[1] + box[3] - 1) / 2, 1)],
        "centroid": [round(float(xs.mean()), 1), round(float(ys.mean()), 1)],
        "base_centre_x": round((baseXs[0] + baseXs[-1]) / 2, 1),
        "width": box[2] - box[0],
        "height": height,
        "area": int(part.sum()),
        "near_background": round(1 - float(strong[part].mean()), 3),
        "enclosed_background_px": int((ndi.binary_fill_holes(part) & ~part).sum()),
        "component_count": len(components),
        "components": components,
    }, partsMap


def edge_cost(rgb):
    total = np.zeros(rgb.shape[:2], np.float32)
    for c in range(3):
        channel = ndi.gaussian_filter(rgb[..., c], 1.0)
        total += np.hypot(ndi.sobel(channel, axis=0), ndi.sobel(channel, axis=1))
    return np.clip(total / 4, 0, 255).astype(np.uint8)


def surface_fill(grey, hole, shape):
    out = grey.copy()
    known = shape & ~hole
    labels, count = ndi.label(hole)
    for sl in ndi.find_objects(labels):
        sl = tuple(slice(max(a.start - 6, 0), a.stop + 6) for a in sl)
        local, localHole, weight = out[sl].copy(), hole[sl], known[sl].astype(np.float32)
        nearest = ndi.distance_transform_edt(weight == 0, return_distances=False, return_indices=True)
        local[localHole] = local[nearest[0], nearest[1]][localHole]
        solid = (shape[sl]).astype(np.float32)
        for _ in range(INPAINT_PASSES):
            blurred = ndi.uniform_filter(local * solid, 3) / np.maximum(ndi.uniform_filter(solid, 3), 1e-6)
            local[localHole] = blurred[localHole]
        out[sl] = local
    return out


def shifted(mask, dx, dy):
    out = np.zeros_like(mask)
    h, w = mask.shape[:2]
    src = mask[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    out[max(dy, 0):max(dy, 0) + src.shape[0], max(dx, 0):max(dx, 0) + src.shape[1]] = src
    return out


def iou(a, b):
    return float((a & b).sum()) / max(float((a | b).sum()), 1.0)


def shift_find(sheetPart, depthPart):
    both = box_of(sheetPart | depthPart)
    x0, y0 = max(both[0] - SEARCH, 0), max(both[1] - SEARCH, 0)
    a = sheetPart[y0:both[3] + SEARCH, x0:both[2] + SEARCH].astype(np.float32)
    b = depthPart[y0:both[3] + SEARCH, x0:both[2] + SEARCH].astype(np.float32)
    overlap = fftconvolve(a, b[::-1, ::-1], mode="same")
    cy, cx = a.shape[0] // 2, a.shape[1] // 2
    window = overlap[max(cy - SEARCH, 0):cy + SEARCH + 1, max(cx - SEARCH, 0):cx + SEARCH + 1]
    score = window / np.maximum(a.sum() + b.sum() - window, 1)
    wy, wx = np.unravel_index(np.argmax(score), score.shape)
    return int(wx + max(cx - SEARCH, 0) - cx), int(wy + max(cy - SEARCH, 0) - cy)


def views_follow(shape, parts):
    labels, count = ndi.label(shape, structure=np.ones((3, 3)))
    index = np.arange(1, count + 1)
    scores = np.stack([ndi.sum(part, labels, index) - 1e-3 * ndi.minimum(ndi.distance_transform_edt(~part), labels, index)
                       for part in parts])
    owner = np.concatenate([[-1], np.argmax(scores, axis=0)]) if count else np.array([-1])
    return [owner[labels] == n for n in range(len(parts))]


def bridges_of(mask, faint):
    parts, _ = ndi.label(specks_drop(mask & ~faint), structure=np.ones((3, 3)))
    labels, count = ndi.label(faint & mask, structure=np.ones((3, 3)))
    bridge = np.zeros(count + 1, bool)
    for i, sl in enumerate(ndi.find_objects(labels), 1):
        sl = tuple(slice(max(a.start - 1, 0), a.stop + 1) for a in sl)
        touched = parts[sl][ndi.binary_dilation(labels[sl] == i, structure=np.ones((3, 3)))]
        bridge[i] = len(np.unique(touched[touched > 0])) > 1
    return bridge[labels]


def depth_read(path, size, views, parts, names, residual, threshold, warnings):
    image = Image.open(path).convert("RGB")
    note = None
    if image.size != size:
        note = "depth map %dx%d resized to the sheet's %dx%d" % (image.size + size)
        warnings.append(note)
        image = image.resize(size, Image.LANCZOS)
    rgb = np.asarray(image).astype(np.int32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    shape = specks_drop(rgb.max(axis=2) > DEPTH_FLOOR)
    engraved = (r > 140) & (r - b > 70) & (r >= g - 10) & shape
    red = engraved & (g < 110)
    depthParts, _ = views_split(shape, names) if len(names) == len(views) else ([], None)
    if len(depthParts) != len(views):
        warnings.append("depth map splits into %d views, the sheet %d: each depth part goes to the sheet view it "
                        "overlaps most" % (len(depthParts), len(views)))
        depthParts = views_follow(shape, parts)
    grey = rgb.mean(axis=2).astype(np.float32)
    grey = surface_fill(grey, ndi.binary_dilation(engraved, iterations=ENGRAVING_HALO) & shape, shape)
    grey16 = np.where(shape, np.round(grey * 257), 0).astype(np.uint16)
    ramp = np.clip(1 - g / np.maximum(r, 1), 0, 1)
    engraving16 = np.where(engraved, np.maximum(np.round(ramp * 65535), 1), 0).astype(np.uint16)
    aligned = np.zeros_like(shape)
    alignedEngraved = np.zeros_like(shape)
    alignedRed = np.zeros_like(shape)
    filled = np.zeros_like(shape)
    absent = np.zeros_like(shape)
    canvas = {"depth": np.zeros_like(grey16), "engraving": np.zeros_like(grey16), "raw": np.zeros(rgb.shape, np.uint8),
              "views": []}
    for i, view in enumerate(views):
        sheetPart = parts[i]
        depthPart = depthParts[i]
        own = ndi.binary_dilation(depthPart, iterations=3)
        if not depthPart.any():
            view["depth"] = None
            canvas["views"].append(None)
            warnings.append("%s: no depth view found" % view["name"])
            continue
        dx, dy = shift_find(sheetPart, depthPart)
        moved = shifted(depthPart, dx, dy)
        missing = moved & ~sheetPart
        inside = missing & ndi.binary_erosion(moved, iterations=FILL_RADIUS)
        holes = flat_regions(inside, residual, threshold)
        fill = inside & ~holes
        engravedPart = shifted(engraved & own, dx, dy)
        redPart = shifted(red & own, dx, dy)
        ownDepth = shifted(np.where(depthPart, grey16, 0).astype(np.uint16), dx, dy)
        ownEngraving = shifted(np.where(own, engraving16, 0).astype(np.uint16), dx, dy)
        canvas["views"].append({"depth": ownDepth, "engraving": ownEngraving, "core": redPart})
        canvas["depth"] = np.maximum(canvas["depth"], ownDepth)
        canvas["engraving"] = np.maximum(canvas["engraving"], ownEngraving)
        ownRaw = shifted(np.where(own[..., None], rgb, 0).astype(np.uint8), dx, dy)
        canvas["raw"] = np.maximum(canvas["raw"], ownRaw)
        depthBox = box_of(depthPart)
        view["depth"] = {
            "bbox_in_depth": depthBox,
            "shift": [dx, dy],
            "iou_before": round(iou(sheetPart, depthPart), 4),
            "iou_after": round(iou(sheetPart, moved), 4),
            "size_difference": [depthBox[2] - depthBox[0] - view["width"], depthBox[3] - depthBox[1] - view["height"]],
            "filled_px": int(fill.sum()),
            "left_open_px": int(holes.sum()),
            "engraving": {
                "count": int(engravedPart.sum()),
                "red_core_count": int(redPart.sum()),
                "bbox": box_of(engravedPart),
                "marks": int(ndi.label(ndi.binary_dilation(engravedPart, iterations=2))[1]),
            },
        }
        aligned |= moved
        alignedEngraved |= engravedPart
        alignedRed |= redPart
        filled |= fill
        absent |= sheetPart & ~ndi.binary_dilation(moved, iterations=FAINT_REACH)
    return aligned, alignedEngraved, filled, note, alignedRed, canvas, absent & (residual < FAINT_FACTOR * threshold)


def scale_read(known, views):
    if not known:
        return None
    byName = {v["name"]: v for v in views}
    used = []
    for entry in known:
        target, studs = entry.split("=")
        name, side = target.split(":")
        if name not in byName or side not in ("height", "width"):
            raise SystemExit("--known %s: no view '%s' with a %s (views: %s)" % (entry, name, side, ", ".join(byName)))
        pixels = byName[name][side]
        used.append({"view": name, "side": side, "pixels": pixels, "studs": float(studs),
                     "px_per_stud": round(pixels / float(studs), 3)})
    return {"px_per_stud": round(float(np.mean([u["px_per_stud"] for u in used])), 3), "from": used}


def outline(mask, width=1):
    edge = mask & ~ndi.binary_erosion(mask)
    return ndi.binary_dilation(edge, iterations=width - 1) if width > 1 else edge


def label_draw(draw, xy, text, fill, face):
    box = draw.textbbox(xy, text, font=face)
    draw.rectangle((box[0] - 4, box[1] - 3, box[2] + 4, box[3] + 3), fill=fill)
    draw.text(xy, text, fill=(255, 255, 255), font=face)


def grey_save(array, path):
    Image.fromarray(array).save(path)


def span_of(array):
    values = array[array > 0]
    return [int(values.min()), int(values.max())] if values.size else None


def files_write(outDir, sheet, views, maps, depth, inputs):
    names = {"review": "sheet_read.png"}
    if depth:
        names.update({"depth": "sheet_depth.png", "engraving": "sheet_engraving.png"})
    for name in names.values():
        if os.path.abspath(os.path.join(outDir, name)) in inputs:
            raise SystemExit("%s in %s is one of the inputs: choose another --out" % (name, outDir))
    if depth:
        grey_save(depth[5]["depth"], os.path.join(outDir, names["depth"]))
        grey_save(depth[5]["engraving"], os.path.join(outDir, names["engraving"]))
    for i, (view, partsMap) in enumerate(zip(views, maps)):
        x0, y0, x1, y1 = view["bbox"]
        folder = os.path.join("views", view["name"])
        os.makedirs(os.path.join(outDir, folder), exist_ok=True)
        files = {key: os.path.join(folder, key + ".png") for key in ("sheet", "mask", "parts")}
        Image.fromarray(sheet[y0:y1, x0:x1].astype(np.uint8)).save(os.path.join(outDir, files["sheet"]))
        grey_save(((partsMap[y0:y1, x0:x1] > 0) * 255).astype(np.uint8), os.path.join(outDir, files["mask"]))
        grey_save(partsMap[y0:y1, x0:x1], os.path.join(outDir, files["parts"]))
        view["crop_box"] = view["bbox"]
        view["files"] = files
        own = depth[5]["views"][i] if depth else None
        if not own:
            continue
        info = view["depth"]
        for key, array in (("depth", own["depth"]), ("engraving", own["engraving"]),
                           ("engraving_core", (own["core"] * 255).astype(np.uint8))):
            files[key] = os.path.join(folder, key + ".png")
            grey_save(array[y0:y1, x0:x1], os.path.join(outDir, files[key]))
        info["depth_range"] = span_of(own["depth"][y0:y1, x0:x1])
        info["engraving_range"] = span_of(own["engraving"][y0:y1, x0:x1])
        info["depth_outside_box_px"] = int((own["depth"] > 0).sum() - (own["depth"][y0:y1, x0:x1] > 0).sum())
    return names


def zoom_row(depth, views, width, height, face):
    row = Image.new("RGB", (width, height), (10, 10, 12))
    draw = ImageDraw.Draw(row)
    shown = [v for v in views if v.get("depth") and v["depth"]["engraving"]["bbox"]]
    cell = width // max(len(shown), 1)
    canvas = depth[5]
    panels = (("depth map", canvas["raw"]), ("depth.png", (canvas["depth"] >> 8).astype(np.uint8)),
              ("engraving.png", (canvas["engraving"] >> 8).astype(np.uint8)))
    for n, view in enumerate(shown):
        x0, y0, x1, y1 = view["depth"]["engraving"]["bbox"]
        x0, y0, x1, y1 = max(x0 - ZOOM_PAD, 0), max(y0 - ZOOM_PAD, 0), x1 + ZOOM_PAD, y1 + ZOOM_PAD
        scale = min((cell - 80) / 3 / (x1 - x0), (height - 70) / (y1 - y0))
        size = (max(int((x1 - x0) * scale), 1), max(int((y1 - y0) * scale), 1))
        left = n * cell + (cell - 3 * size[0] - 40) // 2
        draw.text((left, 8), "%s engraving, x%.1f" % (view["name"], scale), fill=(255, 255, 255), font=face)
        for k, (title, array) in enumerate(panels):
            crop = Image.fromarray(array[y0:y1, x0:x1]).convert("RGB").resize(size, Image.NEAREST)
            px = left + k * (size[0] + 20)
            row.paste(crop, (px, 60))
            draw.text((px, 34), title, fill=(190, 190, 190), font=face)
    return row


def review_draw(sheet, result, mask, depth, path):
    h, w, _ = sheet.shape
    unit = w / 2000
    big, small = font(round(26 * unit)), font(round(17 * unit))
    line = max(round(2 * unit), 2)
    head, foot = round(64 * unit), round(150 * unit)
    views = result["views"]
    upright = result["layout"] == "upright"

    top = Image.fromarray(sheet.astype(np.uint8))
    draw = ImageDraw.Draw(top)
    for i, view in enumerate(views):
        colour = COLOURS[i % len(COLOURS)]
        x0, y0, x1, y1 = view["bbox"]
        draw.rectangle((x0, y0, x1 - 1, y1 - 1), outline=colour, width=line)
        if view["component_count"] > 1:
            for part in view["components"]:
                n = part["index"]
                if part["area"] > BODY_SHARE * view["area"]:
                    continue
                px0, py0, px1, py1 = part["bbox"]
                draw.rectangle((px0 - 2, py0 - 2, px1 + 1, py1 + 1), outline=(255, 255, 255), width=1)
                draw.rectangle((px0 - 3, py0 - 3, px1 + 2, py1 + 2), outline=(0, 0, 0), width=1)
                label_draw(draw, (px0, max(py0 - round(22 * unit), 0)), str(n), (0, 0, 0), small)
        cx, cy = view["centre"]
        draw.line((cx, y0, cx, y1), fill=colour, width=1)
        draw.line((cx - 9 * unit, cy, cx + 9 * unit, cy), fill=colour, width=line)
    if upright and views:
        for key, text in (("ground_row", "ground"), ("top_row", "top")):
            row = result[key]
            for x in range(0, w, round(24 * unit)):
                draw.line((x, row, x + 12 * unit, row), fill=(0, 0, 0), width=line)
            label_draw(draw, (6, row - round(24 * unit) if key == "ground_row" else row + 6), "%s %d" % (text, row),
                       (0, 0, 0), small)

    bottom = np.empty_like(sheet)
    bottom[:] = MASK_BACKDROP
    bottom[mask] = sheet[mask]
    if depth:
        aligned, engraved, filled = depth[:3]
        bottom[filled] = bottom[filled] * 0.45 + np.array(DEPTH_FILL) * 0.55
        bottom[outline(aligned, 2)] = DEPTH_OUTLINE
        bottom[engraved] = ENGRAVING
        bottom[depth[4]] = ENGRAVING_CORE
    bottom = Image.fromarray(bottom.astype(np.uint8))

    rows = [top, bottom]
    captions = [None, "row 2: the foreground mask on dark blue"]
    if depth:
        captions[1] += "; magenta = depth outline after its shift, green = filled from the depth map, yellow and red = engraving rim and core"
        rows.append(Image.fromarray((depth[5]["depth"] >> 8).astype(np.uint8)).convert("RGB"))
        captions.append("row 3: sheet_depth.png, registered, the engraving filled in from the surface around it")
        if any(v.get("depth") and v["depth"]["engraving"]["bbox"] for v in views):
            rows.append(zoom_row(depth, views, w, round(h * 0.75), small))
            captions.append(None)
    footTop = head + sum(row.height for row in rows)
    out = Image.new("RGB", (w, footTop + foot), (24, 24, 28))
    draw = ImageDraw.Draw(out)
    y = head
    for row, caption in zip(rows, captions):
        out.paste(row, (0, y))
        if caption:
            draw.text((12, y + 6), caption, fill=(255, 255, 255), font=small, stroke_width=2, stroke_fill=(0, 0, 0))
        y += row.height
    bg = result["background"]
    status = "%d of %d views" % (result["views_found"], result["views_expected"])
    title = "%s   layout %s   %s   background %s" % (os.path.basename(result["sheet"]), result["layout"], status, bg["hex"])
    draw.text((12, 8), title, fill=(255, 255, 255) if result["status"] == "ok" else (255, 90, 90), font=big)
    draw.rectangle((w - round(60 * unit), 10, w - 12, round(40 * unit)), fill=tuple(bg["rgb"]), outline=(255, 255, 255))
    notes = result["warnings"] or ["no warnings"]
    draw.text((12, round(38 * unit)), " | ".join(notes)[:230], fill=(255, 200, 80) if result["warnings"] else (150, 150, 150),
              font=small)
    for i, view in enumerate(views):
        colour = COLOURS[i % len(COLOURS)]
        x0, y0, x1, y1 = view["bbox"]
        label_draw(draw, (x0, head + max(y0 - round(30 * unit), 2)), view["name"], colour, big)
        lines = ["%d x %d px" % (view["width"], view["height"]),
                 "rows %d-%d  centre x %s" % (view["top"], view["bottom"], view["centre"][0]),
                 "%d component%s, holes %d px" % (view["component_count"], "" if view["component_count"] == 1 else "s",
                                               view["enclosed_background_px"])]
        info = view.get("depth")
        if info:
            lines.append("depth shift %+d, %+d" % tuple(info["shift"]))
            lines.append("IoU %.3f -> %.3f" % (info["iou_before"], info["iou_after"]))
            lines.append("engraving %d px, %d marks" % (info["engraving"]["count"], info["engraving"]["marks"]))
        tx = min(x0, w - round(300 * unit))
        ty = footTop + 6
        draw.rectangle((tx, ty, tx + round(8 * unit), ty + foot - 14), fill=colour)
        for n, text in enumerate(lines):
            draw.text((tx + round(16 * unit), ty + n * round(23 * unit)), text, fill=(235, 235, 235), font=small)
    out.save(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("sheet")
    parser.add_argument("--layout", choices=sorted(LAYOUTS), required=True)
    parser.add_argument("--depth")
    parser.add_argument("--out")
    parser.add_argument("--known", action="append", metavar="VIEW:height|width=STUDS")
    args = parser.parse_args()
    outDir = args.out or os.path.dirname(os.path.abspath(args.sheet))
    os.makedirs(outDir, exist_ok=True)

    sheet = load_rgb(args.sheet)
    h, w, _ = sheet.shape
    warnings = []
    background, residual = background_measure(sheet)
    colour, strong = colour_mask(sheet, residual, background["threshold"])
    colour = specks_drop(colour)
    names = LAYOUTS[args.layout]
    parts, split = views_split(colour, names)
    matches = len(parts) == len(names)
    if not matches:
        warnings.append("found %d views, the %s layout has %d: views are numbered, not named" %
                        (len(parts), args.layout, len(names)))
    if split.get("ambiguous_parts"):
        warnings.append("view split is unsure: a loose part is nearly as close to a second view (%.2f times its gap "
                        "to the view it joined)" % split["least_margin"])
    if split.get("ambiguous"):
        warnings.append("view split is unsure: the narrowest gap kept (%d px) is close to the widest merged (%d px)" %
                        (split["narrowest_gap_kept"], split["widest_gap_merged"]))
    viewNames = names if matches else ["view%d" % (i + 1) for i in range(len(parts))]
    cost = edge_cost(sheet)
    measured = [view_measure(name, part, strong, sheet, cost) for name, part in zip(viewNames, parts)]
    views, maps = [m[0] for m in measured], [m[1] for m in measured]

    depth = None
    mask = colour
    if args.depth:
        depth = depth_read(args.depth, (w, h), views, parts, names, residual, background["threshold"], warnings)
        cut = bridges_of(colour, depth[6])
        mask = specks_drop(colour & ~cut | depth[2])
        filledParts, _ = views_split(mask, names)
        if len(filledParts) == len(views):
            measured = [view_measure(v["name"], part, strong | depth[2], sheet, cost)
                        for v, part in zip(views, filledParts)]
            for old, new in zip(views, measured):
                new[0]["depth"] = old.get("depth")
            views, maps = [m[0] for m in measured], [m[1] for m in measured]
        else:
            warnings.append("the depth fill changed the view count to %d: measurements are from the colour mask" %
                            len(filledParts))
            mask, cut = colour, np.zeros_like(colour)

    for view in views:
        if view["bbox"][0] <= 1 or view["bbox"][1] <= 1 or view["bbox"][2] >= w - 1 or view["bbox"][3] >= h - 1:
            warnings.append("%s touches the image edge: its box is cut off" % view["name"])
        if not args.depth and view["near_background"] > 0.1:
            warnings.append("%s: %d%% of it is near the background colour and rests on edges only; a depth map would "
                            "confirm its outline" % (view["name"], round(view["near_background"] * 100)))
    exploded = next((v for v in views if v["name"] == "exploded"), None)
    if exploded and exploded["component_count"] < 3:
        warnings.append("the exploded view has only %d component(s): check the view order" % exploded["component_count"])

    inputs = [os.path.abspath(path) for path in (args.sheet, args.depth) if path]
    files = files_write(outDir, sheet, views, maps, depth, inputs)
    result = {
        "sheet": os.path.abspath(args.sheet),
        "depth": os.path.abspath(args.depth) if args.depth else None,
        "layout": args.layout,
        "size": [w, h],
        "bbox_format": "[x0, y0, x1, y1], x1 and y1 exclusive",
        "out_dir": os.path.abspath(outDir),
        "files": files,
        "files_format": {
            "paths": "relative to out_dir; a view's files are cropped to its crop_box, the sheet_ files are full canvas",
            "parts": "8-bit, 0 background, n = the component with index n",
            "depth": "16-bit grey, already shifted by the view's depth.shift: 0 background, 8-bit grey x 257, nearest "
                     "65535, farthest about 12336 (#303030), each view stretched to its own range; engraving replaced "
                     "by the surface around it",
            "engraving": "16-bit grey, already shifted: 0 none, 1 the yellow surface rim, 65535 pure red, the deepest",
            "engraving_core": "8-bit mask of the red core, the engraving's shape without its yellow rim",
        } if depth else {
            "paths": "relative to out_dir; a view's files are cropped to its crop_box",
            "parts": "8-bit, 0 background, n = the component with index n",
        },
        "background": background,
        "mask": {
            "method": "colour distance + edges" + (" + registered depth map" if args.depth else ""),
            "foreground_fraction": round(float(mask.mean()), 4),
            "depth_filled_px": int(depth[2].sum()) if depth else None,
            "depth_cut_px": int(cut.sum()) if depth else None,
        },
        "views_expected": len(names),
        "views_found": len(views),
        "status": "ok" if matches else "count_mismatch",
        "split": split,
        "warnings": warnings,
        "views": views,
        "scale": scale_read(args.known, views),
    }
    if args.layout == "upright" and views:
        bottoms = [v["bottom"] for v in views]
        tops = [v["top"] for v in views]
        result["ground_row"] = int(np.median(bottoms))
        result["ground_spread"] = max(bottoms) - min(bottoms)
        result["top_row"] = int(np.median(tops))
        result["top_spread"] = max(tops) - min(tops)

    with open(os.path.join(outDir, "sheet.json"), "w") as handle:
        json.dump(result, handle, indent=2)
    review_draw(sheet, result, mask, depth, os.path.join(outDir, "sheet_read.png"))

    print("background %s  threshold %.1f  %s" % (background["hex"], background["threshold"], result["mask"]["method"]))
    print("views: %d found, %d expected (%s)" % (len(views), len(names), result["status"]))
    for view in views:
        text = "  %-13s box %s  centre x %s  %d component(s)" % (view["name"], view["bbox"], view["centre"][0],
                                                                view["component_count"])
        if view.get("depth"):
            info = view["depth"]
            text += "  shift %+d,%+d  IoU %.3f -> %.3f  engraving %d px" % (
                info["shift"][0], info["shift"][1], info["iou_before"], info["iou_after"], info["engraving"]["count"])
        print(text)
    if "ground_row" in result:
        print("ground row %d (spread %d)  top row %d (spread %d)" % (result["ground_row"], result["ground_spread"],
                                                                     result["top_row"], result["top_spread"]))
    if result["scale"]:
        print("scale %.3f px per stud" % result["scale"]["px_per_stud"])
    for warning in warnings:
        print("warning: " + warning)
    print(os.path.join(outDir, "sheet_read.png"))


main()
