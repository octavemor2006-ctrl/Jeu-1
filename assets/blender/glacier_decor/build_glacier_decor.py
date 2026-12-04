# Snowball Rush — décor du Glacier (lot 4, voir docs/ASSETS.md §4.6).
# À lancer dans Blender (Scripting → Ouvrir → Exécuter) : crée une scène neuve avec les 4 modèles.
# Unités : 1 unité Blender = 1 stud. Avant = -Y (devient le LookVector Roblox), haut = +Z.
# Origine de chaque objet : centre de la base (au sol). Les modèles sont rangés côte à côte pour
# l'aperçu ; l'export (../tools/export_roblox.py) les remet à l'origine.
#
#   SR_Deco_Tree     sapin 20 studs (mis à l'échelle 12 / 20 / 30 dans Studio) : Trunk, Leaves, Snow
#   SR_Deco_Crystal  grappe de cristaux 8 studs (mise à l'échelle 4 à 10)       : Crystal
#   SR_Deco_Snowman  bonhomme de neige 9 studs                                 : Body, Accent, Coal
#   SR_Deco_Sign     panneau de distance 16 studs, face avant = -Y (texte dans Studio) : Posts, Board, Snow
#
# La falaise de glace modulaire prévue au lot 4 est remplacée par le Terrain Roblox
# (Builders/TrackDecorBuilder) : plus léger sur mobile et il épouse la pente de la piste.
import bpy, bmesh, math, random
from mathutils import Matrix, Vector, noise

bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0
scene.view_settings.view_transform = 'Standard'
random.seed(11)


def principled(m):
    for n in m.node_tree.nodes:
        if n.type == 'BSDF_PRINCIPLED':
            return n


def mat(name, rgb, rough=0.6, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = principled(m)
    col = (*[c / 255 for c in rgb], 1)
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
    m.diffuse_color = col
    return m


# Nom du matériau = réglage Roblox à faire dans Studio : RBX_<Matériau>_<Teinte>
M = {
    "Snow": mat("RBX_Snow", (244, 250, 255), 0.9),
    "Wood": mat("RBX_Wood_Brown", (124, 84, 58), 0.8),
    "Pine": mat("RBX_SmoothPlastic_PineGreen", (46, 110, 96), 0.7),
    "Ice": mat("RBX_Glass_IceBlue", (143, 211, 255), 0.1, alpha=0.8),
    "Orange": mat("RBX_SmoothPlastic_Orange", (255, 138, 61), 0.5),
    "Coal": mat("RBX_SmoothPlastic_Coal", (40, 44, 52), 0.6),
    "Board": mat("RBX_SmoothPlastic_GlacierBlue", (63, 140, 214), 0.5),
}

coll = bpy.data.collections.new("SR_GlacierDecor")
scene.collection.children.link(coll)


def merge(bms):
    out = bmesh.new()
    for b in bms:
        tmp = bpy.data.meshes.new("tmp")
        b.to_mesh(tmp)
        b.free()
        out.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    return out


def new_obj(name, bm, material, location, smooth=True, angle=35):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    o = bpy.data.objects.new(name, me)
    o.location = location
    coll.objects.link(o)
    if smooth:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(angle))
    else:
        me.shade_flat()
    return o


def cone(r1, r2, depth, z, segments=10, x=0.0, y=0.0):
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=segments, radius1=r1, radius2=r2, depth=depth)
    bmesh.ops.translate(b, verts=b.verts, vec=(x, y, z + depth / 2))
    return b


def sphere(r, center, subdiv=2, squash=1.0):
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=subdiv, radius=r)
    for v in b.verts:
        v.co.z *= squash
    bmesh.ops.translate(b, verts=b.verts, vec=center)
    return b


def box(size, center, bevel=0.0):
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    for v in b.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel > 0:
        bmesh.ops.bevel(b, geom=list(b.verts) + list(b.edges), offset=bevel, segments=2, affect='EDGES')
    bmesh.ops.translate(b, verts=b.verts, vec=center)
    return b


# ---------------- Sapin (20 studs) ----------------
X = 0.0
tiers = [  # (rayon bas, base z, hauteur)
    (6.0, 3.0, 8.0),
    (4.6, 7.5, 7.0),
    (3.1, 11.5, 6.5),
    (1.7, 15.2, 4.8),
]
trunk = cone(1.0, 0.8, 3.5, 0.0, segments=8)
leaves, snow = [], []
for r, z, h in tiers:
    leaves.append(cone(r, 0.25, h, z, segments=10))
    # calotte de neige : couvre le haut du cône, bord inférieur ondulé
    cap_h = h * 0.5
    cap_z = z + h - cap_h
    r_at = 0.25 + (r - 0.25) * (cap_h / h)
    c = cone(r_at * 1.14, 0.3, cap_h + 0.2, cap_z, segments=10)
    for v in c.verts:
        if v.co.z < cap_z + 0.05:
            ang = math.atan2(v.co.y, v.co.x)
            v.co.z += 0.35 * math.sin(ang * 5 + z)
    snow.append(c)
new_obj("SR_Deco_Tree_Trunk", trunk, M["Wood"], (X, 0, 0), angle=40)
new_obj("SR_Deco_Tree_Leaves", merge(leaves), M["Pine"], (X, 0, 0), smooth=False)
new_obj("SR_Deco_Tree_Snow", merge(snow), M["Snow"], (X, 0, 0), angle=40)

# ---------------- Cristal (8 studs) ----------------
X = 16.0
shards = []
for i, (h, r, tilt, ang) in enumerate([(8.0, 1.1, 0, 0), (5.5, 0.85, 22, 40), (4.6, 0.75, 25, 160), (3.6, 0.6, 30, 260), (5.0, 0.8, 18, 300)]):
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=6, radius1=r, radius2=r, depth=h * 0.75)
    bmesh.ops.translate(b, verts=b.verts, vec=(0, 0, h * 0.375))
    tip = bmesh.new()
    bmesh.ops.create_cone(tip, cap_ends=True, segments=6, radius1=r, radius2=0.0, depth=h * 0.25)
    bmesh.ops.translate(tip, verts=tip.verts, vec=(0, 0, h * 0.75 + h * 0.125))
    shard = merge([b, tip])
    rot = Matrix.Rotation(math.radians(ang), 4, 'Z') @ Matrix.Rotation(math.radians(tilt), 4, 'X')
    bmesh.ops.transform(shard, matrix=rot, verts=shard.verts)
    off = 0 if i == 0 else 1.7
    bmesh.ops.translate(shard, verts=shard.verts, vec=(off * math.cos(math.radians(ang + 90)), off * math.sin(math.radians(ang + 90)), -0.2))
    shards.append(shard)
cr = merge(shards)
for v in cr.verts:
    v.co.z = max(v.co.z, 0.0)  # rien sous le sol
new_obj("SR_Deco_Crystal", cr, M["Ice"], (X, 0, 0), smooth=False)

# ---------------- Bonhomme de neige (9 studs) ----------------
X = 30.0
body = merge([
    sphere(2.4, (0, 0, 2.1), squash=0.92),
    sphere(1.7, (0, 0, 5.4), squash=0.95),
    sphere(1.2, (0, 0, 7.75)),
])
for v in body.verts:
    v.co.z = max(v.co.z, 0.0)
new_obj("SR_Deco_Snowman_Body", body, M["Snow"], (X, 0, 0), angle=50)
nose = cone(0.22, 0.03, 1.1, 0.0, segments=8)
bmesh.ops.transform(nose, matrix=Matrix.Rotation(math.radians(90), 4, 'X'), verts=nose.verts)
bmesh.ops.translate(nose, verts=nose.verts, vec=(0, -1.15, 7.7))
scarf = bmesh.new()
bmesh.ops.create_cone(scarf, cap_ends=True, segments=16, radius1=1.32, radius2=1.22, depth=0.5)
bmesh.ops.translate(scarf, verts=scarf.verts, vec=(0, 0, 6.75))
tail = box((0.5, 0.25, 1.5), (0.7, -1.15, 6.1), bevel=0.08)
new_obj("SR_Deco_Snowman_Accent", merge([nose, scarf, tail]), M["Orange"], (X, 0, 0), angle=40)
coal = []
for (x, z) in [(-0.42, 8.05), (0.42, 8.05)]:
    coal.append(sphere(0.16, (x, -1.08, z), subdiv=1))
for z in (5.9, 5.3, 4.7):
    coal.append(sphere(0.2, (0, -1.62 - (5.9 - z) * 0.05, z), subdiv=1))
new_obj("SR_Deco_Snowman_Coal", merge(coal), M["Coal"], (X, 0, 0), angle=60)

# ---------------- Panneau de distance (16 studs) ----------------
X = 46.0
# poteaux DERRIÈRE le panneau (+Y) : la face avant, où va le texte, reste dégagée
posts = merge([cone(0.45, 0.4, 13.0, 0.0, segments=8, x=-3.8, y=0.8), cone(0.45, 0.4, 13.0, 0.0, segments=8, x=3.8, y=0.8)])
new_obj("SR_Deco_Sign_Posts", posts, M["Wood"], (X, 0, 0), angle=40)
# panneau 10 x 4, épaisseur 0,6 ; face avant (texte) vers -Y
board = box((10.0, 0.6, 4.0), (0, 0, 11.0), bevel=0.35)
new_obj("SR_Deco_Sign_Board", board, M["Board"], (X, 0, 0), angle=40)
cap = box((10.3, 0.9, 0.6), (0, 0, 13.15), bevel=0.28)
for v in cap.verts:
    if v.co.z > 13.2:
        v.co.z += 0.25 * (1 + math.sin(v.co.x * 1.3))
new_obj("SR_Deco_Sign_Snow", cap, M["Snow"], (X, 0, 0), angle=50)

# ---------------- Aperçu ----------------
ground = bpy.data.meshes.new("Apercu_Sol")
gb = bmesh.new()
bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=60)
gb.to_mesh(ground)
gb.free()
ground.materials.append(M["Snow"])
g = bpy.data.objects.new("Apercu_Sol", ground)
g.location = (23, 10, 0)
scene.collection.objects.link(g)

sun = bpy.data.lights.new("Apercu_Soleil", 'SUN')
sun.energy = 1.6
so = bpy.data.objects.new("Apercu_Soleil", sun)
so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
scene.collection.objects.link(so)
camd = bpy.data.cameras.new("Apercu_Cam")
cam = bpy.data.objects.new("Apercu_Cam", camd)
cam.location = (23, -62, 22)
cam.rotation_euler = (math.radians(76), 0, 0)
camd.lens = 40
scene.collection.objects.link(cam)
scene.camera = cam
if scene.world is None:
    scene.world = bpy.data.worlds.new("World")
scene.world.use_nodes = True
for n in scene.world.node_tree.nodes:
    if n.type == 'BACKGROUND':
        n.inputs["Color"].default_value = (0.75, 0.85, 0.95, 1)
        n.inputs["Strength"].default_value = 0.45
scene.render.resolution_x, scene.render.resolution_y = 1280, 560
