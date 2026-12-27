"""Makes the phone game's models and textures from the team's files in Assets/3D.

Needs: pip install bpy pillow
Run:   python tools/make_models.py

Wheels come out turned so the cut edge sits at 0 degrees: cut_N is the wheel with N slices
gone, filling from N * 11.25 degrees round to 360. The scale is split into the parts that move.
"""
import math
import os

import bpy  # First: it brings mathutils with it.
from mathutils import Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..")
SOURCE = os.path.join(HERE, "..", "..", "Assets", "3D")
MESHES = os.path.join(SOURCE, "Meshes")

SLICES = 32
STEP = 360 / SLICES
# Where the gap starts in the team's files, counter-clockwise from +X seen from above.
EDGE = 258.75


def bring_in(name):
    """The meshes in one file, moved into place."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MESHES, name))
    new = [o for o in bpy.data.objects if o not in before]
    found = {}
    for o in new:
        if o.type == "MESH":
            o.data.transform(o.matrix_world)
            o.parent = None
            o.matrix_world = Matrix()
            found[o.name] = o
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    return found


def join(objects, name):
    objects = list(objects)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    return o


def plain(o, *names):
    """Replaces an object's materials with empty named ones. The game makes the real ones."""
    count = max(1, len(names))
    kept = [min(p.material_index, count - 1) for p in o.data.polygons]
    o.data.materials.clear()
    for n in names or (o.name,):
        o.data.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    for p, i in zip(o.data.polygons, kept):
        p.material_index = i


def pivot(o, at):
    """Moves an object's origin without moving the object."""
    o.data.transform(Matrix.Translation(-Vector(at)))
    o.location = at


def wheels():
    for gone in range(SLICES):
        name = "cheese-wheel-full.fbx" if gone == 0 else f"cheese-wheel-cut-{gone}.fbx"
        o = join(bring_in(os.path.join("Modular", name)).values(), f"cut_{gone}")
        m = o.data
        m.transform(Matrix.Rotation(math.radians(-EDGE), 4, "Z"))
        plain(o, "rind", "inside")
        uv = m.uv_layers[0].data
        for p in m.polygons:
            c, n = p.center, p.normal
            out = Vector((c.x, c.y, 0)).normalized()
            # The two cut faces are upright and don't face outwards. The rest is rind.
            cut = abs(n.z) < .3 and abs(n.dot(out)) < .5
            p.material_index = 1 if cut else 0
            p.use_smooth = not cut
            around = math.atan2(c.y, c.x)
            for i in p.loop_indices:
                v = m.vertices[m.loops[i].vertex_index].co
                if cut:
                    uv[i].uv = (math.hypot(v.x, v.y) * 1.6, v.z * 1.6)
                elif abs(n.z) > .5:
                    uv[i].uv = (v.x + .5, v.y + .5)
                else:
                    a = around + math.remainder(math.atan2(v.y, v.x) - around, math.tau)
                    uv[i].uv = (a / math.tau * 3, v.z)
        m.set_sharp_from_angle(angle=math.radians(40))


def scale():
    p = bring_in("scale.fbx")
    middle, hang = (0, 0, 1.171), 1.094
    groups = {
        "scale_stand": (["Sphere001", "Sphere002", "Cylinder040"], None),
        "scale_arm": (["Cylinder001"], middle),
        "scale_pan_left": (["Cylinder002", "Cylinder003", "Sphere003"], (-.698, 0, hang)),
        "scale_pan_right": (["Cylinder004", "Cylinder005", "Sphere004"], (.684, 0, hang)),
    }
    for name, (parts, at) in groups.items():
        o = join([p[x] for x in parts], name)
        plain(o, "scale")
        if at:
            pivot(o, at)


def rats():
    for i in (1, 2, 3):
        p = bring_in(os.path.join("Rats", f"SM_Rat_0{i}.fbx"))
        eyes = [o for n, o in p.items() if n.startswith("Eyes")]
        plain(join([o for o in p.values() if o not in eyes], f"rat_{i}"), f"rat_{i}")
        plain(join(eyes, f"rat_{i}_eyes"), "eyes")


def everything_else():
    for file, name, looks in [
        ("SM_Counter.fbx", "counter", ("counter_1", "counter_2", "counter_3")),
        ("SM_Shelf.fbx", "shelf", ()),
        ("SM_Pipe.fbx", "pipe", ()),
        ("cutting-board.fbx", "board", ()),
        ("knife-edged.fbx", "knife", ()),
        ("bell-ringer.fbx", "bell", ()),
        ("jar-tips.fbx", "tip_jar", ()),
        ("money-bag.fbx", "money_bag", ()),
        ("wine-bottle.fbx", "bottle", ()),
        ("wine-glass.fbx", "glass", ()),
        ("meat-link-curved.fbx", "sausage", ()),
        ("Meat-Steak.fbx", "steak", ()),
    ]:
        plain(join(bring_in(file).values(), name), *looks)


# (made, size, from)
TEXTURES = [
    ("parmesan", 512, "Texture Maps/Inner Cheese/Cheese Inner 1/Cheese-1-Alpha.png"),
    ("cheddar", 512, "Texture Maps/Inner Cheese/Cheese Inner 2/Cheese-2-Alpha.png"),
    ("gouda", 512, "Texture Maps/Inner Cheese/Cheese Inner 3/Cheese-3-Alpha.png"),
    ("parmesan_n", 512, "Texture Maps/Inner Cheese/Cheese Inner 1/Cheese-1-Norm.png"),
    ("cheddar_n", 512, "Texture Maps/Inner Cheese/Cheese Inner 2/Cheese-2-Norm.png"),
    ("gouda_n", 512, "Texture Maps/Inner Cheese/Cheese Inner 3/Cheese-3-Norm.png"),
    ("parmesan_rind", 512, "Texture Maps/Cheese Rinds/Cheese Rind 1/Rind-1-Alpha.png"),
    ("cheddar_rind", 512, "Texture Maps/Cheese Rinds/Cheese Rind 2/Rind-2-Alpha.png"),
    ("gouda_rind", 512, "Texture Maps/Cheese Rinds/Cheese Rind 3/Rind-3-Alpha.png"),
    ("wood", 512, "Textures/Wood/TextureSquare_DefaultMaterial_BaseMap.png"),
    ("wood_n", 512, "Textures/Wood/TextureSquare_DefaultMaterial_Normal.png"),
    ("brick", 512, "Textures/Brick/TextureSquare_DefaultMaterial_BaseMap.png"),
    ("brick_n", 512, "Textures/Brick/TextureSquare_DefaultMaterial_Normal.png"),
    ("rat_1", 1024, "Textures/Rats/Rat_01/SM_Rat_01_Material _29_BaseMap.png"),
    ("rat_2", 1024, "Textures/Rats/Rat_02/SM_Rat_01_Material _29_BaseMap.png"),
    ("rat_n", 1024, "Textures/Rats/Rat_01/SM_Rat_01_Material _29_Normal.png"),
    ("knife", 512, "Texture Maps/Prebaked/Cheese Knife 1/knife-edged_DefaultMaterial_AlbedoTransparency.png"),
    ("scale", 1024, "Texture Maps/Prebaked/Scale/scale_DefaultMaterial_AlbedoTransparency.png"),
    ("bell", 256, "Texture Maps/Prebaked/Bell Ringer/bell-ringer_DefaultMaterial_AlbedoTransparency.png"),
    ("tip_jar", 512, "Texture Maps/Prebaked/Tip Jar/jar-tips_DefaultMaterial_AlbedoTransparency.png"),
    ("money_bag", 512, "Texture Maps/Prebaked/Money Bag/money-bag_DefaultMaterial_AlbedoTransparency.png"),
    ("bottle", 512, "Texture Maps/Prebaked/Wine Bottle/wine-bottle_DefaultMaterial_AlbedoTransparency.png"),
    ("sausage", 512, "Texture Maps/Prebaked/Meat Links/meatllink_alpha.png"),
    ("steak", 512, "Texture Maps/Prebaked/Meat Steak/Meat-Steak_DefaultMaterial_AlbedoTransparency.png"),
    ("herbs", 512, "Texture Maps/Prebaked/hanging herbs.png"),
]
# Pure red has nothing for the light to work with and looks flat, so it's warmed up a little.
SOFTEN = {"gouda_rind": (214, 82, 58)}
SEE_THROUGH = {"herbs", "tip_jar"}


def textures():
    for name, size, source in TEXTURES:
        picture = Image.open(os.path.join(SOURCE, source))
        picture = picture.convert("RGBA" if name in SEE_THROUGH else "RGB")
        picture.thumbnail((size, size), Image.LANCZOS)
        if name in SOFTEN:
            picture = Image.blend(picture, Image.new("RGB", picture.size, SOFTEN[name]), .45)
        picture.save(os.path.join(OUT, "textures", name + ".webp"), quality=88)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wheels()
    scale()
    rats()
    everything_else()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, "models", "shop.glb"), export_format="GLB",
        export_yup=True, export_tangents=True, export_materials="EXPORT", export_animations=False)
    textures()
