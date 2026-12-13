"""Finds faces that lie in the same plane, facing the same way, and overlap: the pairs Roblox draws as flicker (z-fighting).
Run in Blender on a .blend: blender -b <file.blend> -P overlaps.py -- <object> [<object> ...]. Prints each overlapping pair's
plane, the overlap's centre and its area in square studs, worst first."""
import sys
from collections import defaultdict

import bmesh
import bpy
import numpy as np
from mathutils import Vector

PLANE_TOLERANCE = 2e-4
NORMAL_DIGITS = 3
SAMPLES = 6
MIN_AREA = 1e-5
LIMIT = 400


def overlapsTriangles(objects):
    tris = []
    for obj in objects:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.transform(obj.matrix_world)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        for face in bm.faces:
            if face.calc_area() < MIN_AREA:
                continue
            tris.append((obj.name, face.index, face.normal.copy(), [v.co.copy() for v in face.verts], face.calc_area()))
        bm.free()
    return tris


def overlapsInside(p, a, b, c, normal):
    for u, v in ((a, b), (b, c), (c, a)):
        if (v - u).cross(p - u).dot(normal) < -1e-7:
            return False
    return True


def overlapsSamples(a, b, c):
    points = []
    for i in range(1, SAMPLES):
        for j in range(1, SAMPLES - i):
            s, t = i / SAMPLES, j / SAMPLES
            points.append(a + (b - a) * s + (c - a) * t)
    return points + [(a + b + c) / 3]


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [o.name for o in bpy.data.objects if o.type == "MESH"]
    tris = overlapsTriangles([bpy.data.objects[n] for n in names])
    planes = defaultdict(list)
    for tri in tris:
        n = tri[2]
        key = tuple(round(c, NORMAL_DIGITS) for c in n)
        offset = round(n.dot(tri[3][0]) / PLANE_TOLERANCE)
        planes[key, offset].append(tri)
    found = []
    for (normal, _), group in planes.items():
        if len(group) < 2:
            continue
        n = Vector(normal).normalized()
        for i in range(len(group)):
            for j in range(i + 1, len(group)):
                a, b = group[i], group[j]
                samples = overlapsSamples(*a[3])
                hits = [p for p in samples if overlapsInside(p, *b[3], n)]
                if not hits:
                    continue
                share = len(hits) / len(samples)
                centre = sum(hits, Vector()) / len(hits)
                found.append((share * a[4], a[0], b[0], tuple(round(c, 3) for c in centre), normal))
    found.sort(reverse=True)
    print(f"{len(found)} overlapping coplanar triangle pairs")
    for area, first, second, centre, normal in found[:LIMIT]:
        print(f"  {area:.5f} sq studs at {centre} facing {normal} ({first} / {second})")


main()
