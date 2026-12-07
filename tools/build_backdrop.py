"""Studio backdrop walls -> stream/jm_ps_backdrop_<id>.ydr + .ytyp, one prop per texture.

Usage: python -I tools/build_backdrop.py
  Paints the textures (PIL), builds a flat two-sided wall in headless Blender (Sollumz RDR, shader `standard`),
  compiles with jm_jewels' rdr2_ydr_compiler. Origin = bottom centre, wall spans X, faces -Y and +Y.
"""
import math
import random
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEX, OUT, STREAM = ROOT / "tools/tex", ROOT / "tools/xml", ROOT / "stream"
BLENDER = r"D:\Programs\Blender\blender.exe"
JEWELS = ROOT.parent / "jm_jewels/tools"
COMPILER = JEWELS / "rdr2_compiler/bin/rdr2_ydr_compiler.exe"
MB = JEWELS / "Assets/Rings/ring_variants/tex/ring_silver_mb.dds"
WIDTH, HEIGHT = 3.3, 4.0  # metres, keep in sync with config.lua backdrop
IDS = ("white", "grey", "drape", "sky", "landscape")
LOD = "60.0"

ARCH = """<?xml version="1.0" encoding="UTF-8"?>
<CMapTypes>
  <extensions />
  <archetypes>
    <Item type="CBaseArchetypeDef">
      <lodDist value="{lod}" />
      <flags value="0" />
      <specialAttribute value="0" />
      <bbMin {bbmin} />
      <bbMax {bbmax} />
      <bsCentre {bsc} />
      <bsRadius value="{bsr}" />
      <hdTextureDist value="15.0" />
      <name>{name}</name>
      <textureDictionary />
      <clipDictionary />
      <drawableDictionary />
      <physicsDictionary />
      <assetType>ASSET_TYPE_DRAWABLE</assetType>
      <assetName>{name}</assetName>
      <extensions />
    </Item>
  </archetypes>
  <name>{name}</name>
  <dependencies />
  <compositeEntityTypes />
</CMapTypes>
"""


def paint(kind):
    """backdrop image at wall aspect, returned square (the wall UV stretches it back)"""
    from PIL import Image, ImageDraw, ImageFilter
    rnd = random.Random(kind)
    w, h = 820, 1024

    def cloud(cells, blur, lo=0, hi=255):
        s = Image.new("L", cells)
        s.putdata([rnd.randint(lo, hi) for _ in range(cells[0] * cells[1])])
        return s.resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(blur))

    if kind == "white":
        n = cloud((40, 50), 6, 236, 250)
        im = Image.merge("RGB", [n.point(lambda v: v), n.point(lambda v: v - 2), n.point(lambda v: v - 7)])
    elif kind == "grey":
        n, px = cloud((16, 20), 40, 120, 200), None
        im = Image.new("RGB", (w, h))
        px, c = im.load(), n.load()
        for y in range(h):
            for x in range(w):
                dx, dy = (x - w / 2) / (w / 2), (y - h * 0.45) / (h / 2)
                v = c[x, y] * (1 - 0.45 * min(1, math.hypot(dx, dy)))
                px[x, y] = (int(v * 0.92 + 20), int(v * 0.86 + 18), int(v * 0.76 + 14))
    elif kind == "drape":
        im = Image.new("RGB", (w, h))
        px, n = im.load(), cloud((8, 10), 30, 0, 40).load()
        folds = [(rnd.uniform(40, 90), rnd.uniform(0, 6.28)) for _ in range(3)]
        for x in range(w):
            f = sum(math.sin(x / p * 6.28 + o) for p, o in folds) / 3
            for y in range(h):
                v = 0.55 + 0.4 * f * (0.6 + 0.4 * y / h) + n[x, y] / 255 * 0.3
                px[x, y] = (int(70 * v + 8), int(22 * v + 6), int(20 * v + 6))
    else:
        im = Image.new("RGB", (w, h))
        d = ImageDraw.Draw(im)
        for y in range(h):  # sky: pale at the horizon, darker up top
            t = y / h
            d.line([(0, y), (w, y)], fill=(int(120 + 90 * t), int(128 + 84 * t), int(140 + 70 * t)))
        cl = cloud((10, 12), 35, 0, 255).point(lambda v: max(0, v - 120) * 2)
        im.paste((236, 232, 222), mask=cl.point(lambda v: min(255, v)))
        if kind == "landscape":
            hz = int(h * 0.68)
            for layer, (col, amp) in enumerate((((118, 122, 118), 50), ((84, 88, 76), 34), ((58, 60, 48), 22))):
                base = hz + layer * 60
                pts = [(0, h)] + [(x, base - amp * (0.5 + 0.5 * math.sin(x / (90 + 40 * layer) + layer * 2.1))
                                  - rnd.uniform(0, 6)) for x in range(0, w + 10, 10)] + [(w, h)]
                d.polygon(pts, fill=col)
            for _ in range(9):  # tree clumps on the near hill
                x, y, r = rnd.randint(0, w), hz + rnd.randint(70, 110), rnd.randint(28, 60)
                d.ellipse([x - r, y - r * 1.6, x + r, y + r * 0.4], fill=(46, 50, 38))
            im = im.filter(ImageFilter.GaussianBlur(3))
        im = im.filter(ImageFilter.GaussianBlur(2))
    return im.resize((1024, 1024), Image.BICUBIC)


def build(kind):
    from PIL import Image
    name = f"jm_ps_backdrop_{kind}"
    ab = TEX / f"{name}_ab.png"
    paint(kind).save(ab)
    for k, px in (("nm", (128, 128, 255, 255)), ("ma", (0, 230, 255, 255))):  # flat normal; RDR _ma metal 0, rough .9, ao 1
        Image.new("RGBA", (64, 64), px).save(TEX / f"{name}_{k}.png")
    Image.new("RGBA", (256, 1), (255, 255, 255, 255)).save(TEX / f"{name}_pl.png")
    for k in ("ab", "nm", "ma", "pl"):
        png = TEX / f"{name}_{k}.png"
        with Image.open(png) as im:
            im.convert("RGBA").save(png.with_suffix(".dds"), **({} if k == "pl" else {"pixel_format": "DXT1"}))
    r = subprocess.run([BLENDER, "-b", "--python-exit-code", "1", "--python", __file__, "--", name], capture_output=True, text=True, errors="replace")
    assert r.returncode == 0, (name, r.stdout[-2000:], r.stderr[-2000:])
    xml = OUT / f"{name}.ydr.xml"
    body = xml.read_text(encoding="utf-8")
    r = subprocess.run([str(COMPILER), str(xml), "-o", str(STREAM / f"{name}.ydr"), "-t", str(TEX)], capture_output=True, text=True)
    assert r.returncode == 0, (r.stdout[-2000:], r.stderr[-2000:])
    v = lambda tag: re.search(rf'<{tag} (x="[^"]*" y="[^"]*" z="[^"]*") />', body)[1]
    (STREAM / f"{name}.ytyp").write_text(ARCH.format(
        name=name, lod=LOD, bbmin=v("BoundingBoxMin"), bbmax=v("BoundingBoxMax"), bsc=v("BoundingSphereCenter"),
        bsr=re.search(r'<BoundingSphereRadius value="([^"]*)"', body)[1]), encoding="utf-8")
    print("built", name, (STREAM / f"{name}.ydr").stat().st_size, "bytes")


try:
    import bpy
except ImportError:
    for d in (TEX, OUT, STREAM):
        d.mkdir(parents=True, exist_ok=True)
    (TEX / "ring_silver_mb.dds").write_bytes(MB.read_bytes())
    for kind in sys.argv[1:] or IDS:
        build(kind)
    raise SystemExit(0)

import importlib

NAME = sys.argv[sys.argv.index("--") + 1]
base = "bl_ext.user_default.sollumz_rdr_dev"
sm = importlib.import_module(base + ".ydr.shader_materials")
RDR = importlib.import_module(base + ".sollumz_properties").SollumzGame("sollumz_rdr3")
convert = importlib.import_module(base + ".tools.drawablehelper").convert_objs_to_single_drawable

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
x, z = WIDTH / 2, HEIGHT
V = [(-x, 0, 0), (x, 0, 0), (x, 0, z), (-x, 0, z)]
# front faces -Y (CCW seen from -Y), back is the same quad reversed with mirrored U so the image reads right from both sides
F = [(0, 1, 2, 3), (4, 7, 6, 5)]
me = bpy.data.meshes.new("backdrop_model")
me.from_pydata(V + V, [], F)
me.update()
uv0 = me.uv_layers.new(name="UVMap 0")
UV = {0: (0, 0), 1: (1, 0), 2: (1, 1), 3: (0, 1), 4: (1, 0), 5: (0, 0), 6: (0, 1), 7: (1, 1)}  # Blender V up; exporter flips to DX
for poly in me.polygons:
    for li in poly.loop_indices:
        uv0.data[li].uv = UV[me.loops[li].vertex_index]
uv1 = me.uv_layers.new(name="UVMap 1")
for i, d in enumerate(uv0.data):
    uv1.data[i].uv = d.uv
ca = me.color_attributes.new("Color 1", "BYTE_COLOR", "CORNER")
ca.data.foreach_set("color_srgb", [1.0, 1.0, 0.0, 1.0] * len(me.loops))  # blue 0 = white palette column, no tint
ob = bpy.data.objects.new("backdrop_model", me)
bpy.context.scene.collection.objects.link(ob)

img = lambda k: bpy.data.images.load(str(TEX / f"{NAME}_{k}.png"), check_existing=True)
mb = bpy.data.images.load(str(TEX / "ring_silver_mb.dds"), check_existing=True)
mb.name = "ring_silver_mb"
me.materials.append(bpy.data.materials.new("standard"))
nodes = sm.create_shader("standard", RDR, in_place_material=me.materials[0]).node_tree.nodes
for n in nodes:
    if n.bl_idname == "ShaderNodeTexImage":
        n.texture_properties.embedded = True
        n.texture_properties.extra_flags = 402685954
for node, im in {"diffusetex": img("ab"), "bumptex": img("nm"), "speculartex": img("ma"), "speculartex2": mb, "tintpalettetex": img("pl")}.items():
    nodes[node].image = im
for n, v in {"fresnel": 0.2, "pbrtweak_metallic": 0.0, "pbrglassiness": 0.0}.items():
    nodes[n].set(0, v)

root = convert([ob], RDR)
root.name = NAME
bpy.ops.object.select_all(action="DESELECT")
root.select_set(True)
bpy.context.view_layer.objects.active = root
assert bpy.ops.sollumz.export_assets(directory=str(OUT), direct_export=True) == {"FINISHED"}, NAME
