# Snowball Rush — export FBX vers Roblox Studio (réglages de docs/ASSETS.md §6.1).
#
# Utilisation dans Blender (onglet Scripting) :
#   1. Ouvrir ce fichier et l'exécuter une fois (définit export_assets).
#   2. Appeler export_assets(GROUPS, dossier) où GROUPS = { "NomDuFichier": ["Objet1", "Objet2"] }.
# Chaque groupe devient UN fichier .fbx (un Model dans Studio, une MeshPart par objet).
# Les objets sont exportés à l'origine, sans échelle ni rotation de présentation :
# la position/échelle d'aperçu est remise à zéro le temps de l'export, puis restaurée.
import os
import bpy


def export_assets(groups, folder):
    os.makedirs(folder, exist_ok=True)
    view_layer = bpy.context.view_layer
    written = []
    for file_name, names in groups.items():
        objects = [bpy.data.objects[n] for n in names]
        saved = {o.name: (o.location.copy(), o.rotation_euler.copy(), o.scale.copy()) for o in objects}
        for o in view_layer.objects:
            o.select_set(False)
        for o in objects:
            o.location = (0, 0, 0)
            o.rotation_euler = (0, 0, 0)
            o.scale = (1, 1, 1)
            o.select_set(True)
        view_layer.objects.active = objects[0]
        path = os.path.join(folder, file_name + ".fbx")
        try:
            bpy.ops.export_scene.fbx(
                filepath=path,
                use_selection=True,
                object_types={'MESH'},
                apply_unit_scale=True,
                apply_scale_options='FBX_SCALE_ALL',
                axis_forward='-Z',
                axis_up='Y',
                bake_space_transform=True,
                use_mesh_modifiers=True,
                mesh_smooth_type='FACE',
                add_leaf_bones=False,
                bake_anim=False,
                path_mode='COPY',
                embed_textures=True,
            )
            written.append(path)
        finally:
            for o in objects:
                loc, rot, sc = saved[o.name]
                o.location, o.rotation_euler, o.scale = loc, rot, sc
                o.select_set(False)
    return written
