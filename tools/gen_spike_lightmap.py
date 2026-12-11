#!/usr/bin/env python3
"""Génère la scène de test des lightmaps (spike V0.7), en deux versions :
- spike_lightmap_baked.tscn : lumières en mode statique + LightmapGI (à précalculer) ;
- spike_lightmap_realtime.tscn : mêmes lumières en temps réel, sans GI (référence « avant »).
Salle de nuit 10 × 4 × 10 m : clair de lune bleu par une fenêtre, lampe ambrée, mobilier en blocs.
"""
import math
import pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "tests" / "spikes" / "render"

# (nom, taille, position, couleur albedo)
BLOCKS = [
    ("Floor", (10, 0.2, 10), (0, -0.1, 0), (0.62, 0.58, 0.52)),
    ("Ceiling", (10, 0.2, 10), (0, 4.1, 0), (0.80, 0.78, 0.74)),
    ("WallBack", (10, 4, 0.2), (0, 2, -5.1), (0.78, 0.74, 0.68)),
    ("WallLeft", (0.2, 4, 10), (-5.1, 2, 0), (0.55, 0.36, 0.28)),
    ("WallFront", (10, 4, 0.2), (0, 2, 5.1), (0.78, 0.74, 0.68)),
    # Mur droit percé d'une fenêtre de 3 × 2 m (x = 5,1 ; fenêtre entre z = -1,5 et 1,5, y = 1 à 3)
    ("WallRightA", (0.2, 4, 3.5), (5.1, 2, -3.25), (0.78, 0.74, 0.68)),
    ("WallRightB", (0.2, 4, 3.5), (5.1, 2, 3.25), (0.78, 0.74, 0.68)),
    ("WallRightSill", (0.2, 1, 3), (5.1, 0.5, 0), (0.78, 0.74, 0.68)),
    ("WallRightLintel", (0.2, 1, 3), (5.1, 3.5, 0), (0.78, 0.74, 0.68)),
    ("Counter", (4, 1.1, 0.8), (-2, 0.55, -3.8), (0.22, 0.15, 0.11)),
    ("Table", (1.4, 0.75, 1.4), (1.2, 0.375, 0.5), (0.28, 0.19, 0.13)),
    ("Column", (0.6, 4, 0.6), (-1.5, 2, 1.5), (0.80, 0.78, 0.74)),
    ("Crate", (0.9, 0.9, 0.9), (3.6, 0.45, -3.6), (0.45, 0.42, 0.38)),
]


def basis_look_dir(d):
    """Base (lignes) d'un nœud dont l'axe -Z pointe dans la direction d."""
    n = math.sqrt(sum(c * c for c in d)); z = [-c / n for c in d]
    x = [z[2], 0.0, -z[0]]; n = math.sqrt(sum(c * c for c in x)); x = [c / n for c in x]
    y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
    return [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]]


def look_at(pos, tgt):
    return basis_look_dir([tgt[i] - pos[i] for i in range(3)]) + list(pos)


def tf(vals):
    return "Transform3D(%s)" % ", ".join("%.6g" % (v + 0.0) for v in vals)


def scene(baked: bool) -> str:
    bake_mode = 2 if baked else 1  # 2 = statique (direct + indirect précalculés), 1 = dynamique
    subs, nodes = [], []
    for i, (name, size, pos, col) in enumerate(BLOCKS):
        subs.append(f'[sub_resource type="StandardMaterial3D" id="mat{i}"]\nalbedo_color = Color({col[0]}, {col[1]}, {col[2]}, 1)\nroughness = 0.85\n')
        subs.append(f'[sub_resource type="BoxMesh" id="mesh{i}"]\nmaterial = SubResource("mat{i}")\nsize = Vector3({size[0]}, {size[1]}, {size[2]})\nadd_uv2 = true\n')
        nodes.append(f'[node name="{name}" type="MeshInstance3D" parent="Room"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {pos[0]}, {pos[1]}, {pos[2]})\nmesh = SubResource("mesh{i}")\n')
    subs.append('[sub_resource type="Environment" id="env"]\nbackground_mode = 1\nbackground_color = Color(0.03, 0.05, 0.11, 1)\n'
                'ambient_light_source = 2\nambient_light_color = Color(0.10, 0.13, 0.22, 1)\nambient_light_energy = 0.25\n'
                'tonemap_mode = 2\ntonemap_white = 6.0\nglow_enabled = true\n')
    sun = basis_look_dir([-0.75, -0.55, 0.25]) + [0, 6, 0]
    lamp_shadow = "false" if baked else "true"
    out = [f'[gd_scene load_steps={len(subs) + 1} format=3]\n'] + subs + [
        '[node name="SpikeLightmap" type="Node3D"]\n',
        '[node name="WorldEnvironment" type="WorldEnvironment" parent="."]\nenvironment = SubResource("env")\n',
        f'[node name="Moon" type="DirectionalLight3D" parent="."]\ntransform = {tf(sun)}\nlight_color = Color(0.55, 0.68, 1, 1)\nlight_energy = 1.6\nlight_bake_mode = {bake_mode}\nshadow_enabled = true\n',
        f'[node name="Lamp" type="OmniLight3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -2.5, 2.3, -2.6)\nlight_color = Color(1, 0.68, 0.36, 1)\nlight_energy = 2.2\nlight_bake_mode = {bake_mode}\nshadow_enabled = {lamp_shadow}\nomni_range = 7.0\n',
        '[node name="Room" type="Node3D" parent="."]\n',
    ] + nodes
    if baked:
        out.append('[node name="LightmapGI" type="LightmapGI" parent="."]\nquality = 1\nbounces = 3\ntexel_scale = 2.0\ninterior = true\n')
    shots = {"Shot_A_Wide": ((-4.3, 1.7, 4.3), (1.5, 1.2, -1.5)), "Shot_B_Window": ((-3.5, 1.6, -1.0), (5, 1.6, 0.5)),
             "Shot_C_Counter": ((1.5, 1.5, 0.0), (-2.5, 0.9, -4.2))}
    out.append('[node name="Shots" type="Node3D" parent="."]\n')
    for n, (p, t) in shots.items():
        out.append(f'[node name="{n}" type="Marker3D" parent="Shots"]\ntransform = {tf(look_at(p, t))}\n')
    return "\n".join(out)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "spike_lightmap_baked.tscn").write_text(scene(True), encoding="utf-8")
    (OUT / "spike_lightmap_realtime.tscn").write_text(scene(False), encoding="utf-8")
    print("Scènes écrites dans", OUT)
