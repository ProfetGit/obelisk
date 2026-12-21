"""3D model cards: turn a model file on this computer into a .glb the panel can draw.

.glb is used as it is (copied), .bbmodel is converted here, everything else goes
through a factory-fresh Blender with script auto-run off.
"""
import base64
import json
import math
import os
import shutil
import struct
import subprocess

BLENDER_EXT = {".blend", ".gltf", ".obj", ".stl", ".ply", ".fbx"}
EXT = BLENDER_EXT | {".glb", ".bbmodel"}

EXPORT = r'''
import bpy, os, sys
src, out = sys.argv[sys.argv.index("--") + 1:]
ext = os.path.splitext(src)[1].lower()
if ext == ".blend":
    bpy.ops.wm.open_mainfile(filepath=src, use_scripts=False)
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    op = {".gltf": bpy.ops.import_scene.gltf, ".fbx": bpy.ops.import_scene.fbx, ".obj": bpy.ops.wm.obj_import,
          ".stl": bpy.ops.wm.stl_import, ".ply": bpy.ops.wm.ply_import}[ext]
    op(filepath=src)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_cameras=False, export_lights=False)
'''

# Corners of each cube face as seen from outside: top left, top right, bottom right, bottom left.
# 0 picks the "from" value of that axis, 1 the "to" value.
FACES = {
    "north": ((1, 1, 0), (0, 1, 0), (0, 0, 0), (1, 0, 0)),
    "south": ((0, 1, 1), (1, 1, 1), (1, 0, 1), (0, 0, 1)),
    "east": ((1, 1, 1), (1, 1, 0), (1, 0, 0), (1, 0, 1)),
    "west": ((0, 1, 0), (0, 1, 1), (0, 0, 1), (0, 0, 0)),
    "up": ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1)),
    "down": ((0, 0, 1), (1, 0, 1), (1, 0, 0), (0, 0, 0)),
}


def turn(p, rotation, origin):
    """Blockbench rotation: X, then Y, then Z, around an origin."""
    v = [p[i] - origin[i] for i in range(3)]
    for axis in (0, 1, 2):
        a = math.radians((rotation or (0, 0, 0))[axis])
        if a:
            i, j = (axis + 1) % 3, (axis + 2) % 3
            v[i], v[j] = v[i] * math.cos(a) - v[j] * math.sin(a), v[i] * math.sin(a) + v[j] * math.cos(a)
    return [v[i] + origin[i] for i in range(3)]


def bbmodel(src, out):
    with open(src, encoding="utf-8") as f:
        m = json.load(f)
    res = m.get("resolution") or {}
    textures = m.get("textures") or []
    groups = {g.get("uuid"): g for g in m.get("groups") or []}
    chains = {}

    def walk(nodes, chain):
        for n in nodes:
            if isinstance(n, str):
                chains[n] = chain
            elif isinstance(n, dict):
                g = {**groups.get(n.get("uuid"), {}), **n}
                walk(g.get("children") or [], [g] + chain)

    walk(m.get("outliner") or [], [])
    parts = {}  # texture index -> (positions, uvs, normals)

    def polygon(tex, points, uvs):
        """A convex face, counter clockwise from outside."""
        tex = tex if isinstance(tex, int) and 0 <= tex < len(textures) else None
        t = textures[tex] if tex is not None else {}
        w, h = t.get("uv_width") or res.get("width") or 16, t.get("uv_height") or res.get("height") or 16
        a, b, c = points[0], points[1], points[2]
        u, v = [b[i] - a[i] for i in range(3)], [c[i] - a[i] for i in range(3)]
        n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
        length = math.sqrt(sum(x * x for x in n)) or 1
        n = [x / length for x in n]
        pos, uv, nor = parts.setdefault(tex, ([], [], []))
        for k in range(1, len(points) - 1):
            for i in (0, k, k + 1):
                pos.append([x / 16 for x in points[i]])
                uv.append([uvs[i][0] / w, uvs[i][1] / h])
                nor.append(n)

    for e in m.get("elements") or []:
        if e.get("visibility") is False:
            continue

        def place(p):
            p = turn(p, e.get("rotation"), e.get("origin") or (0, 0, 0))
            for g in chains.get(e.get("uuid"), []):
                p = turn(p, g.get("rotation"), g.get("origin") or (0, 0, 0))
            return p

        if e.get("type", "cube") == "cube":
            grow = e.get("inflate") or 0
            ends = ([x - grow for x in e["from"]], [x + grow for x in e["to"]])
            for name, face in (e.get("faces") or {}).items():
                if name not in FACES or ("texture" in face and face["texture"] is None):
                    continue
                u1, v1, u2, v2 = face.get("uv") or (0, 0, 16, 16)
                uvs = [(u1, v1), (u2, v1), (u2, v2), (u1, v2)]
                r = int(face.get("rotation", 0) // 90)
                uvs = [uvs[(i - r) % 4] for i in range(4)]
                points = [place([ends[c[i]][i] for i in range(3)]) for c in FACES[name]]
                order = (0, 3, 2, 1)
                polygon(face.get("texture"), [points[i] for i in order], [uvs[i] for i in order])
        elif e.get("type") == "mesh":
            off = e.get("origin") or (0, 0, 0)
            for face in (e.get("faces") or {}).values():
                keys = face.get("vertices") or []
                if len(keys) < 3:
                    continue
                if len(keys) == 4:
                    keys = sort_quad(keys, e["vertices"])
                points = []
                for k in keys:
                    local = turn(e["vertices"][k], e.get("rotation"), (0, 0, 0))
                    p = [local[i] + off[i] for i in range(3)]
                    for g in chains.get(e.get("uuid"), []):
                        p = turn(p, g.get("rotation"), g.get("origin") or (0, 0, 0))
                    points.append(p)
                polygon(face.get("texture"), points, [(face.get("uv") or {}).get(k, (0, 0)) for k in keys])
    if not parts:
        raise ValueError("nothing to show")
    write_glb(out, parts, textures)


def sort_quad(keys, verts):
    """Mesh quads are not stored in order: order them by angle around the middle."""
    p = [verts[k] for k in keys]
    mid = [sum(x[i] for x in p) / 4 for i in range(3)]
    rel = [[x[i] - mid[i] for i in range(3)] for x in p]
    a, b = rel[0], rel[1]
    n = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]

    def angle(v):
        cross = [a[1] * v[2] - a[2] * v[1], a[2] * v[0] - a[0] * v[2], a[0] * v[1] - a[1] * v[0]]
        size = math.sqrt(sum(x * x for x in n)) or 1
        return math.atan2(sum(cross[i] * n[i] for i in range(3)) / size, sum(a[i] * v[i] for i in range(3)))

    return [keys[i] for i in sorted(range(4), key=lambda i: angle(rel[i]))]


def write_glb(out, parts, textures):
    blob = bytearray()
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0}], "meshes": [{"primitives": []}],
         "materials": [], "accessors": [], "bufferViews": [], "images": [], "textures": [],
         "samplers": [{"magFilter": 9728, "minFilter": 9728}]}

    def view(data):
        while len(blob) % 4:
            blob.append(0)
        g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        blob.extend(data)
        return len(g["bufferViews"]) - 1

    def accessor(rows, kind):
        flat = [x for r in rows for x in r]
        a = {"bufferView": view(struct.pack("<%df" % len(flat), *flat)), "componentType": 5126, "count": len(rows), "type": kind}
        a["min"] = [min(r[i] for r in rows) for i in range(len(rows[0]))]
        a["max"] = [max(r[i] for r in rows) for i in range(len(rows[0]))]
        g["accessors"].append(a)
        return len(g["accessors"]) - 1

    for tex, (pos, uv, nor) in parts.items():
        material = {"pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 1}, "doubleSided": True, "alphaMode": "MASK"}
        source = textures[tex].get("source", "") if tex is not None else ""
        if source.startswith("data:image/png;base64,"):
            g["images"].append({"bufferView": view(base64.b64decode(source.split(",", 1)[1])), "mimeType": "image/png"})
            g["textures"].append({"source": len(g["images"]) - 1, "sampler": 0})
            material["pbrMetallicRoughness"]["baseColorTexture"] = {"index": len(g["textures"]) - 1}
        g["materials"].append(material)
        g["meshes"][0]["primitives"].append({"attributes": {"POSITION": accessor(pos, "VEC3"), "TEXCOORD_0": accessor(uv, "VEC2"),
                                                           "NORMAL": accessor(nor, "VEC3")}, "material": len(g["materials"]) - 1})
    for k in ("images", "textures"):
        if not g[k]:
            del g[k]
    while len(blob) % 4:
        blob.append(0)
    g["buffers"] = [{"byteLength": len(blob)}]
    head = json.dumps(g).encode()
    head += b" " * (-len(head) % 4)
    with open(out, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(blob)))
        f.write(struct.pack("<I4s", len(head), b"JSON") + head)
        f.write(struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))


def to_glb(src, out):
    """True when `out` now holds the model."""
    ext = os.path.splitext(src)[1].lower()
    tmp = out[:-4] + ".tmp.glb"
    try:
        if ext == ".glb":
            shutil.copyfile(src, tmp)
        elif ext == ".bbmodel":
            bbmodel(src, tmp)
        elif ext in BLENDER_EXT:
            subprocess.run(["blender", "-b", "--factory-startup", "--disable-autoexec", "--python-expr", EXPORT, "--", src, tmp],
                           capture_output=True, timeout=120)
        os.replace(tmp, out)
        return True
    except (OSError, ValueError, KeyError, TypeError, IndexError, subprocess.SubprocessError):
        return False


def take_animations(path):
    """Move a .glb's animations out of the file and return them, so the panel can play, pause and switch them.

    Skinned and shape-key animations stay in the file, where Qt plays them by itself.
    """
    try:
        with open(path, "rb") as f:
            raw = f.read()
        size = struct.unpack_from("<I", raw, 12)[0]
        g, rest = json.loads(raw[20:20 + size]), raw[20 + size:]
        if not g.get("animations") or g.get("skins"):
            return []
        blob = rest[8:]

        def read(i):
            a = g["accessors"][i]
            view = g["bufferViews"][a["bufferView"]]
            n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
            code, top = {5126: ("f", 1), 5120: ("b", 127), 5121: ("B", 255), 5122: ("h", 32767), 5123: ("H", 65535)}[a["componentType"]]
            step = view.get("byteStride") or n * struct.calcsize(code)
            start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
            return [[x / top for x in struct.unpack_from("<%d%s" % (n, code), blob, start + k * step)] for k in range(a["count"])]

        out, budget = [], 400_000
        for number, anim in enumerate(g["animations"][:12]):
            tracks = []
            for c in anim["channels"]:
                node, kind = c["target"].get("node"), c["target"]["path"]
                if node is None or kind not in ("translation", "rotation", "scale"):
                    continue
                s = anim["samplers"][c["sampler"]]
                times = [t[0] for t in read(s["input"])]
                values = read(s["output"])
                if s.get("interpolation") == "CUBICSPLINE":
                    values = values[1::3]
                budget -= len(times)
                if budget < 0:
                    return []
                g["nodes"][node]["name"] = "anim%d" % node
                tracks.append({"node": "anim%d" % node, "path": kind, "step": s.get("interpolation") == "STEP",
                               "times": times, "values": values})
            if not tracks:
                continue
            first = min(t["times"][0] for t in tracks)
            for t in tracks:
                t["times"] = [round(x - first, 4) for x in t["times"]]
            out.append({"name": str(anim.get("name") or "Animation %d" % (number + 1))[:30],
                        "length": max(t["times"][-1] for t in tracks), "tracks": tracks})
        if not out:
            return []
        del g["animations"]
        head = json.dumps(g).encode()
        head += b" " * (-len(head) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(head) + len(rest)) + struct.pack("<I4s", len(head), b"JSON") + head + rest)
        return out
    except (OSError, ValueError, KeyError, TypeError, IndexError, struct.error):
        return []
