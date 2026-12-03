# Snowball Rush — construction du kit piste Glacier (lot 1, voir docs/ASSETS.md).
# À lancer dans Blender (Scripting → Ouvrir → Exécuter) : crée une scène neuve avec tous les objets.
# Unités : 1 unité Blender = 1 stud. Avant = -Y (devient le LookVector Roblox), haut = +Z.
# Exception connue : les chevrons de l'accélérateur v1 pointent vers +Y ; studio_dress_track.luau les retourne.
import bpy, bmesh, math, random
from mathutils import Vector, noise

bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0
scene.view_settings.view_transform = 'Standard'  # couleurs proches de celles de Roblox
random.seed(7)


def principled(m):
    for n in m.node_tree.nodes:
        if n.type == 'BSDF_PRINCIPLED':
            return n


def mat(name, rgb, rough=0.6, emit=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = principled(m)
    col = (*[c / 255 for c in rgb], 1)
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
    m.diffuse_color = col
    return m


# Le nom du matériau indique le matériau Roblox à régler dans Studio (RBX_<Matériau>_<Teinte>).
M = {
    "Snow": mat("RBX_Snow", (244, 250, 255), 0.9),
    "Ice": mat("RBX_Glass_IceBlue", (95, 184, 240), 0.1, alpha=0.85),
    "Slate": mat("RBX_Slate_Blue", (74, 90, 112), 0.8),
    "NeonGold": mat("RBX_Neon_Gold", (255, 210, 63), 0.4, emit=0.6),
    "Frame": mat("RBX_SmoothPlastic_White", (240, 244, 250), 0.4),
    "Mud": mat("RBX_Mud_Purple", (122, 92, 122), 0.95),
}

coll = bpy.data.collections.new("SR_GlacierKit")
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


def new_obj(name, bm, material, smooth=True, angle=35):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    o = bpy.data.objects.new(name, me)
    coll.objects.link(o)
    if smooth:
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(angle))  # équivalent « Auto Smooth »
    else:
        me.shade_flat()
    return o


def slab_from_poly(points, z0, z1):
    """Prisme plat à partir d'un contour 2D (sens anti-horaire)."""
    b = bmesh.new()
    bottom = [b.verts.new((x, y, z0)) for x, y in points]
    top = [b.verts.new((x, y, z1)) for x, y in points]
    b.faces.new(bottom[::-1])
    b.faces.new(top)
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        b.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4])
    return b


def rounded_rect(w, h, r, seg=4):
    pts = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# ---------- Boule : diamètre 1 (mise à l'échelle dans Studio), origine au centre ----------
bm = bmesh.new()
# Blender 5 : subdivisions=1 donne l'icosaèdre de base (20 faces) ; 4 → 1 280 triangles
bmesh.ops.create_icosphere(bm, subdivisions=4, radius=0.5)
for v in bm.verts:
    # mottes de neige : creux marqués (jusqu'à -0,35 stud) et bosses limitées (+0,25 stud max pour une boule de 7)
    n = noise.noise(v.co * 5.0 + Vector((3.1, 1.7, 5.2)))
    k = 0.035 * n if n > 0 else 0.10 * n
    v.co = v.co.normalized() * (0.5 * (1 + k))
new_obj("SR_Snowball_Base", bm, M["Snow"], angle=28)

parts = []
for i in range(12):
    d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))).normalized()
    h = random.uniform(0.04, 0.06)  # dépasse de 0,3 à 0,4 stud pour une boule de 7
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=5, radius1=0.055, radius2=0.0, depth=h * 2)
    rot = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    for v in b.verts:
        v.co = rot @ v.co + d * 0.49
    parts.append(b)
new_obj("SR_Snowball_Crystals", merge(parts), M["Ice"], smooth=False)

# ---------- Bloc de glace : 8 (X) × 4 (Y) × 5 (Z), origine au sol ----------
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * 8, v.co.y * 4, v.co.z * 4.5 + 2.25))
bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.45, segments=1, affect='EDGES')
for v in bm.verts:
    if v.co.z > 0.1:
        v.co += Vector((random.uniform(-.08, .08), random.uniform(-.08, .08), random.uniform(-.05, .05)))
new_obj("SR_Obstacle_IceBlock", bm, M["Ice"], smooth=False)

bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * 7.6, v.co.y * 3.6, v.co.z * 0.6 + 4.7))
bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.28, segments=3, affect='EDGES')
for v in bm.verts:
    if v.co.z > 4.75:
        v.co.z += 0.12 * max(0.0, 1 - (abs(v.co.x) / 3.8) ** 2)  # dessus bombé, sommet ≤ 5,3
new_obj("SR_Obstacle_IceBlock_Snow", bm, M["Snow"], angle=50)

# ---------- Rocher : diamètre 8, origine au centre ----------
def rock_radius(co, extra=0.0):
    n = noise.noise(co.normalized() * 1.4 + Vector((9, 2, 4)))
    return 4.0 * (1 + 0.07 * n) + extra

bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=3, radius=4.0)
for v in bm.verts:
    v.co = v.co.normalized() * rock_radius(v.co)
new_obj("SR_Obstacle_Rock", bm, M["Slate"], smooth=False)

bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=4, radius=4.0)
for v in bm.verts:
    v.co = v.co.normalized() * rock_radius(v.co, 0.15)
cut = [v for v in bm.verts if v.co.z < 1.6 + noise.noise(v.co * 0.8) * 0.5]
bmesh.ops.delete(bm, geom=cut, context='VERTS')
new_obj("SR_Obstacle_Rock_Snow", bm, M["Snow"], angle=60)

# ---------- Accélérateur : 1 × 1 (X largeur, Y longueur vers le bas de la pente), épaisseur 0,02 ----------
outer = rounded_rect(1.0, 1.0, 0.12)
inner = rounded_rect(0.86, 0.92, 0.08)
fb = bmesh.new()
ring = [fb.verts.new((x, y, 0.0)) for x, y in outer] + [fb.verts.new((x, y, 0.0)) for x, y in inner]
n = len(outer)
for i in range(n):
    j = (i + 1) % n
    fb.faces.new((ring[i], ring[j], ring[n + j], ring[n + i]))
ext = bmesh.ops.extrude_face_region(fb, geom=list(fb.faces))
for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
    v.co.z = 0.02
new_obj("SR_Boost_Pad_Frame", merge([fb, slab_from_poly(inner, 0.0, 0.008)]), M["Frame"], smooth=False)

chevrons = []
for k in range(3):
    y0 = -0.3 + k * 0.3  # v1 : les chevrons pointent vers +Y, donc vers l'ARRIÈRE dans Roblox (compensé à l'habillage)
    # contour d'un chevron « ^ » épais, sens anti-horaire
    pts = [(-0.32, y0 - 0.08), (0.0, y0 + 0.08), (0.32, y0 - 0.08), (0.32, y0), (0.0, y0 + 0.16), (-0.32, y0)]
    chevrons.append(slab_from_poly(pts, 0.008, 0.018))
new_obj("SR_Boost_Pad_Arrows", merge(chevrons), M["NeonGold"], smooth=False)

# ---------- Ralentisseur : flaque 1 × 1, épaisseur 0,015 ----------
pts = []
for i in range(28):
    a = 2 * math.pi * i / 28
    r = 0.5 * (0.86 + 0.14 * noise.noise(Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, 0.3))))
    pts.append((r * math.cos(a), r * math.sin(a)))
bubbles = []
for (x, y, s) in ((-0.2, 0.15, 0.05), (0.18, -0.1, 0.04), (0.05, 0.28, 0.03), (-0.1, -0.25, 0.035)):
    b = bmesh.new()
    bmesh.ops.create_uvsphere(b, u_segments=8, v_segments=4, radius=s)
    bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.z < -1e-4], context='VERTS')
    for v in b.verts:
        v.co = Vector((v.co.x + x, v.co.y + y, v.co.z * 0.5 + 0.015))
    bubbles.append(b)
new_obj("SR_Slow_Patch", merge([slab_from_poly(pts, 0.0, 0.015)] + bubbles), M["Mud"], smooth=False)

# ---------- Présentation : objets côte à côte, à leur taille de jeu (l'export remet tout à l'origine) ----------
PREVIEW = {
    "SR_Snowball_Base": ((0, 0, 3.5), 7), "SR_Snowball_Crystals": ((0, 0, 3.5), 7),
    "SR_Obstacle_IceBlock": ((12, 0, 0), 1), "SR_Obstacle_IceBlock_Snow": ((12, 0, 0), 1),
    "SR_Obstacle_Rock": ((24, 0, 4), 1), "SR_Obstacle_Rock_Snow": ((24, 0, 4), 1),
    "SR_Boost_Pad_Frame": ((-14, 0, 0), (12, 26, 10)), "SR_Boost_Pad_Arrows": ((-14, 0, 0), (12, 26, 10)),
    "SR_Slow_Patch": ((-34, 0, 0), (24, 30, 10)),
}
for o in coll.objects:
    loc, sc = PREVIEW[o.name]
    o.location = loc
    o.scale = (sc, sc, sc) if isinstance(sc, (int, float)) else sc


# ---------- Studio d'aperçu (collection « Apercu », jamais exportée) ----------
pc = bpy.data.collections.new("Apercu")
scene.collection.children.link(pc)
ground_me = bpy.data.meshes.new("Apercu_Sol")
gb = bmesh.new()
bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=70)
gb.to_mesh(ground_me)
gb.free()
ground_me.materials.append(mat("Apercu_Sol", (205, 228, 255), 0.9))
ground = bpy.data.objects.new("Apercu_Sol", ground_me)
ground.location = (-5, 0, -0.01)
pc.objects.link(ground)
cam = bpy.data.objects.new("Apercu_Cam", bpy.data.cameras.new("Apercu_Cam"))
cam.data.lens = 32
cam.location = (-5, -62, 30)
cam.rotation_euler = (Vector((-5, 0, 2)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
pc.objects.link(cam)
scene.camera = cam
sun = bpy.data.objects.new("Apercu_Soleil", bpy.data.lights.new("Apercu_Soleil", 'SUN'))
sun.data.energy = 1.6
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-30))
pc.objects.link(sun)
scene.world = scene.world or bpy.data.worlds.new("World")
for node in scene.world.node_tree.nodes:
    if node.type == 'BACKGROUND':
        node.inputs[0].default_value = (0.62, 0.78, 0.95, 1)
        node.inputs[1].default_value = 0.45
scene.render.resolution_x, scene.render.resolution_y = 1400, 700
