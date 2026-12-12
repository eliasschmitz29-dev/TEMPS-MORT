#!/usr/bin/env python3
"""Génère les niveaux de l'acte I (V2 express) en scènes .tscn lisibles par Godot.

Pourquoi un générateur : la géométrie est faite de blocs (GreyboxBlock + surfaces de la DA V2).
La décrire en coordonnées dans un script reste relisible, diffable et rejouable, et produit des
scènes ordinaires que l'éditeur peut ensuite retoucher.

Usage : python3 tools/gen_levels.py   (écrit scenes/levels/level_0X_*.tscn)
Conventions : le joueur regarde vers -Z au départ ; y = 0 est le sol ; unités en mètres.
"""
from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_CHUNK = 6.0  # longueur max d'un bloc : le renderer Compatibility limite les lumières par objet

EXT = {
    "level": ('Script', 'res://scripts/level/level_controller.gd'),
    "block": ('Script', 'res://scripts/level/greybox_block.gd'),
    "player": ('PackedScene', 'res://scenes/player/player.tscn'),
    "pool": ('Script', 'res://scenes/projectiles/projectile_pool.gd'),
    "hud": ('Script', 'res://scenes/ui/hud.gd'),
    "env": ('Environment', 'res://scenes/levels/env_night.tres'),
    "enemy": ('Script', 'res://scenes/enemies/glass_enemy.gd'),
    "pickup": ('Script', 'res://scenes/weapons/weapon_pickup.gd'),
    "lamp": ('Script', 'res://scenes/props/lamp.gd'),
    "rain": ('Script', 'res://scenes/fx/rain.gd'),
    "pistol": ('Resource', 'res://data/weapons/pistol.tres'),
    "shotgun": ('Resource', 'res://data/weapons/shotgun.tres'),
    "bottle": ('Resource', 'res://data/weapons/bottle.tres'),
}


def v3(v) -> str:
    return "Vector3(%s, %s, %s)" % tuple(_f(x) for x in v)


def _f(x: float) -> str:
    s = ("%.4f" % x).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def xform(pos, yaw: float = 0.0, roll: float = 0.0) -> str:
    """Transform3D : rotation autour de Y (yaw) puis de Z (roll), base listée par lignes."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    cr, sr = math.cos(roll), math.sin(roll)
    # R = Ry * Rz
    m = [
        [cy * cr, -cy * sr, sy],
        [sr, cr, 0.0],
        [-sy * cr, sy * sr, cy],
    ]
    vals = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2]]
    return "Transform3D(%s, %s)" % (", ".join(_f(x) for x in vals), ", ".join(_f(x) for x in pos))


def look_xform(pos, target) -> str:
    """Caméra / marqueur en pos regardant target (‑Z vers la cible)."""
    fx, fy, fz = (target[0] - pos[0], target[1] - pos[1], target[2] - pos[2])
    n = math.sqrt(fx * fx + fy * fy + fz * fz)
    f = (fx / n, fy / n, fz / n)
    z = (-f[0], -f[1], -f[2])
    up = (0.0, 1.0, 0.0)
    x = (up[1] * z[2] - up[2] * z[1], up[2] * z[0] - up[0] * z[2], up[0] * z[1] - up[1] * z[0])
    xn = math.sqrt(sum(c * c for c in x))
    x = tuple(c / xn for c in x)
    y = (z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0])
    vals = [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]]
    return "Transform3D(%s, %s)" % (", ".join(_f(v) for v in vals), ", ".join(_f(v) for v in pos))


class Level:
    def __init__(self, scene_name: str, title: str, subtitle: str, start_weapon: str | None = None):
        self.scene_name = scene_name
        self.title = title
        self.subtitle = subtitle
        self.start_weapon = start_weapon
        self.nodes: list[str] = []
        self.counts: dict[str, int] = {}
        self.player_pos = (0.0, 0.0, 0.0)
        self.player_yaw = 0.0
        self.moon = ((0.3, -0.55, 0.78), 0.4)
        self.file_name = scene_name.lower()
        self._glass_sizes: dict[str, str] = {}

    def _name(self, prefix: str) -> str:
        n = self.counts.get(prefix, 0)
        self.counts[prefix] = n + 1
        return "%s%02d" % (prefix, n)

    # --- Géométrie -------------------------------------------------------------------------
    def box(self, lo, hi, surface: str, decorative: bool = False, split: bool = True) -> None:
        """Pavé aligné sur les axes, de lo (min) à hi (max). Découpé en tronçons ≤ MAX_CHUNK."""
        lo = list(lo)
        hi = list(hi)
        size = [hi[i] - lo[i] for i in range(3)]
        axis = 0 if size[0] >= size[2] else 2
        pieces = max(1, math.ceil(size[axis] / MAX_CHUNK - 1e-6)) if split else 1
        step = size[axis] / pieces
        for k in range(pieces):
            a = list(lo)
            b = list(hi)
            a[axis] = lo[axis] + step * k
            b[axis] = lo[axis] + step * (k + 1)
            s = [b[i] - a[i] for i in range(3)]
            c = [(a[i] + b[i]) / 2 for i in range(3)]
            name = self._name("Deco" if decorative else "Block")
            lines = [
                '[node name="%s" type="StaticBody3D" parent="Nav/Geometry"]' % name,
                "transform = %s" % xform(c),
                'script = ExtResource("block")',
                "size = %s" % v3(s),
                'surface = "%s"' % surface,
            ]
            if decorative:
                lines.append("decorative = true")
            self.nodes.append("\n".join(lines))

    def wall_x(self, x0, x1, z, thickness, height, surface, openings=(), y0=0.0) -> None:
        """Mur le long de X à la profondeur z, avec ouvertures (xa, xb, ya, yb)."""
        self._wall(0, x0, x1, z, thickness, height, surface, openings, y0)

    def wall_z(self, z0, z1, x, thickness, height, surface, openings=(), y0=0.0) -> None:
        self._wall(2, z0, z1, x, thickness, height, surface, openings, y0)

    def _wall(self, axis, a0, a1, c, t, height, surface, openings, y0) -> None:
        def mk(u0, u1, v0, v1):
            if u1 - u0 < 0.01 or v1 - v0 < 0.01:
                return
            if axis == 0:
                self.box((u0, v0, c - t / 2), (u1, v1, c + t / 2), surface)
            else:
                self.box((c - t / 2, v0, u0), (c + t / 2, v1, u1), surface)

        cuts = sorted(openings)
        cursor = a0
        for (ua, ub, va, vb) in cuts:
            mk(cursor, ua, y0, height)
            mk(ua, ub, y0, va)  # allège
            mk(ua, ub, vb, height)  # linteau
            cursor = ub
        mk(cursor, a1, y0, height)

    def window_frame_x(self, xa, xb, z, ya, yb, mullions: int = 3) -> None:
        """Menuiseries métalliques d'une fenêtre dans un mur en X (décor, sans collision)."""
        t = 0.08
        for i in range(mullions + 1):
            x = xa + (xb - xa) * i / mullions
            self.box((x - 0.04, ya, z - t), (x + 0.04, yb, z + t), "metal_dark", decorative=True, split=False)
        self.box((xa, (ya + yb) / 2 - 0.03, z - t), (xb, (ya + yb) / 2 + 0.03, z + t), "metal_dark", decorative=True)
        # Vitre invisible : les fenêtres ne se traversent pas.
        self.nodes.append(self._invisible_wall((xa, ya, z - 0.05), (xb, yb + 2.0, z + 0.05)))

    def window_frame_z(self, za, zb, x, ya, yb, mullions: int = 3) -> None:
        t = 0.08
        for i in range(mullions + 1):
            z = za + (zb - za) * i / mullions
            self.box((x - t, ya, z - 0.04), (x + t, yb, z + 0.04), "metal_dark", decorative=True, split=False)
        self.box((x - t, (ya + yb) / 2 - 0.03, za), (x + t, (ya + yb) / 2 + 0.03, zb), "metal_dark", decorative=True)
        self.nodes.append(self._invisible_wall((x - 0.05, ya, za), (x + 0.05, yb + 2.0, zb)))

    def _invisible_wall(self, lo, hi) -> str:
        s = [hi[i] - lo[i] for i in range(3)]
        c = [(lo[i] + hi[i]) / 2 for i in range(3)]
        name = self._name("Pane")
        self._glass_sizes[name] = v3(s)
        return "\n".join([
            '[node name="%s" type="StaticBody3D" parent="Nav/Geometry"]' % name,
            "transform = %s" % xform(c),
            "collision_mask = 0",
            "",
            '[node name="Shape" type="CollisionShape3D" parent="Nav/Geometry/%s"]' % name,
            'shape = SubResource("glass_%s")' % name,
        ])

    # --- Objets ----------------------------------------------------------------------------
    def lamp(self, pos, kind: str = "ceiling", energy: float = 1.6, rng: float = 7.0, yaw: float = 0.0,
             color=(1.0, 0.7, 0.42)) -> None:
        name = self._name("Lamp")
        self.nodes.append("\n".join([
            '[node name="%s" type="Node3D" parent="Lamps"]' % name,
            "transform = %s" % xform(pos, yaw),
            'script = ExtResource("lamp")',
            'kind = "%s"' % kind,
            "light_color = Color(%s, %s, %s, 1)" % tuple(_f(c) for c in color),
            "energy = %s" % _f(energy),
            "light_range = %s" % _f(rng),
        ]))

    def enemy(self, pos, weapon: str | None, yaw: float = math.pi, alert: bool = False, **extra) -> None:
        name = self._name("Glass")
        lines = [
            '[node name="%s" type="CharacterBody3D" parent="Enemies"]' % name,
            "transform = %s" % xform(pos, yaw),
            'script = ExtResource("enemy")',
        ]
        if weapon:
            lines.append('start_weapon = ExtResource("%s")' % weapon)
        if alert:
            lines.append("start_alert = true")
        for k, val in extra.items():
            lines.append("%s = %s" % (k, _f(val) if isinstance(val, float) else val))
        self.nodes.append("\n".join(lines))

    def pickup(self, pos, weapon: str, yaw: float = 0.0, lying: bool = True) -> None:
        name = self._name("Pickup")
        self.nodes.append("\n".join([
            '[node name="%s" type="RigidBody3D" parent="Pickups"]' % name,
            "transform = %s" % xform(pos, yaw, math.pi / 2 if lying else 0.0),
            "sleeping = true",
            'script = ExtResource("pickup")',
            'weapon = ExtResource("%s")' % weapon,
        ]))

    def rain(self, pos, area) -> None:
        name = self._name("Rain")
        self.nodes.append("\n".join([
            '[node name="%s" type="GPUParticles3D" parent="."]' % name,
            "transform = %s" % xform(pos),
            'script = ExtResource("rain")',
            "area = %s" % v3(area),
        ]))

    def shot(self, label: str, pos, target) -> None:
        self.nodes.append("\n".join([
            '[node name="Shot_%s" type="Marker3D" parent="Shots"]' % label,
            "transform = %s" % look_xform(pos, target),
        ]))

    # --- Écriture --------------------------------------------------------------------------
    def write(self) -> Path:
        ext_ids = list(EXT.keys())
        out: list[str] = []
        glass_subs = [n for n in self.nodes if 'SubResource("glass_' in n]
        out.append('[gd_scene load_steps=%d format=3]' % (len(ext_ids) + 2 + len(glass_subs)))
        out.append("")
        for key in ext_ids:
            typ, path = EXT[key]
            out.append('[ext_resource type="%s" path="%s" id="%s"]' % (typ, path, key))
        out.append("")
        out.append('[sub_resource type="NavigationMesh" id="navmesh"]')
        out.append("geometry_parsed_geometry_type = 1")
        out.append("geometry_collision_mask = 1")
        out.append("cell_size = 0.25")
        out.append("cell_height = 0.25")
        out.append("agent_height = 2.0")
        out.append("agent_radius = 0.5")
        out.append("agent_max_climb = 0.25")
        out.append("")
        for n in glass_subs:
            gname = n.split('SubResource("glass_')[1].split('")')[0]
            out.append('[sub_resource type="BoxShape3D" id="glass_%s"]' % gname)
            out.append("size = %s" % self._glass_sizes[gname])
            out.append("")
        out.append('[node name="%s" type="Node3D"]' % self.scene_name)
        out.append('script = ExtResource("level")')
        out.append('level_title = "%s"' % self.title)
        out.append('level_subtitle = "%s"' % self.subtitle)
        if self.start_weapon:
            out.append('start_weapon = ExtResource("%s")' % self.start_weapon)
        out.append("")
        out.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="."]')
        out.append('environment = ExtResource("env")')
        out.append("")
        d, energy = self.moon
        tgt = (d[0], d[1], d[2])
        out.append('[node name="Moon" type="DirectionalLight3D" parent="."]')
        out.append("transform = %s" % look_xform((0.0, 12.0, 0.0), (tgt[0], 12.0 + tgt[1], tgt[2])))
        out.append("light_color = Color(0.5, 0.62, 1, 1)")
        out.append("light_energy = %s" % _f(energy))
        out.append("shadow_enabled = true")
        out.append("shadow_blur = 1.2")
        out.append("directional_shadow_max_distance = 40.0")
        out.append("")
        out.append('[node name="Nav" type="NavigationRegion3D" parent="."]')
        out.append('navigation_mesh = SubResource("navmesh")')
        out.append("")
        out.append('[node name="Geometry" type="Node3D" parent="Nav"]')
        out.append("")
        for group in ("Lamps", "Enemies", "Pickups", "Shots"):
            out.append('[node name="%s" type="Node3D" parent="."]' % group)
            out.append("")
        for n in self.nodes:
            out.append(n)
            out.append("")
        out.append('[node name="Player" parent="." instance=ExtResource("player")]')
        out.append("transform = %s" % xform(self.player_pos, self.player_yaw))
        out.append("")
        out.append('[node name="ProjectilePool" type="Node3D" parent="."]')
        out.append('script = ExtResource("pool")')
        out.append("")
        out.append('[node name="Hud" type="CanvasLayer" parent="."]')
        out.append('script = ExtResource("hud")')
        out.append("")
        path = ROOT / "scenes" / "levels" / ("%s.tscn" % self.file_name)
        path.write_text("\n".join(out))
        return path


# =====================================================================================
# Niveau 1 : Couloir (tutoriel) — un couloir d'hôtel, une grande baie sur la ville au fond.
# =====================================================================================
def level_01() -> Level:
    L = Level("Level01Corridor", "1 · LE COULOIR", "Hôtel, 7e étage, 23 h 47 · ramasse une arme (E)")
    L.file_name = "level_01_corridor"
    L.player_pos = (0.0, 0.0, 1.0)
    H = 3.2
    # Sol, plafond, murs du couloir (x −2..2, z −28..3).
    L.box((-2.0, -0.5, -28.0), (2.0, 0.0, 3.0), "wood_dark")
    L.box((-1.1, 0.0, -27.5), (1.1, 0.012, 2.5), "carpet", decorative=True)
    L.box((-2.0, H, -28.0), (2.0, H + 0.3, 3.0), "ceiling")
    L.wall_x(-2.3, 2.3, 3.15, 0.3, H, "plaster")
    for side in (-1, 1):
        x = side * 2.15
        L.wall_z(-28.0, 3.0, x, 0.3, H, "plaster")
        # Boiseries basses et cimaise en laiton.
        xi = side * 1.98
        L.box((min(xi, xi - side * 0.04), 0.0, -28.0), (max(xi, xi - side * 0.04), 1.05, 3.0), "wood_panel", decorative=True)
        L.box((min(xi, xi - side * 0.06), 1.05, -28.0), (max(xi, xi - side * 0.06), 1.09, 3.0), "brass", decorative=True)
        # Portes des chambres (décor) avec poignée en laiton.
        for k, z in enumerate((-3.5, -10.5, -17.5, -24.5)):
            zz = z + (1.6 if side > 0 else 0.0)
            L.box((min(xi, xi - side * 0.06), 0.0, zz - 0.5), (max(xi, xi - side * 0.06), 2.2, zz + 0.5), "wood_dark", decorative=True, split=False)
            L.box((min(xi, xi - side * 0.1), 1.0, zz + 0.3), (max(xi, xi - side * 0.1), 1.06, zz + 0.4), "brass", decorative=True, split=False)
        # Pilastres : du couvert pour le joueur comme pour les ennemis.
        for z in (-8.0, -15.0, -21.5):
            L.box((min(x, side * 1.6), 0.0, z - 0.35), (max(x, side * 1.6), H, z + 0.35), "concrete")
    # Appliques murales et plafonniers.
    for z in (0.0, -6.0, -12.0, -18.0, -24.0):
        L.lamp((0.0, H - 0.05, z), "ceiling", 1.7, 7.5)
    for z, side in ((-3.0, -1), (-9.0, 1), (-15.0, -1), (-21.0, 1)):
        L.lamp((side * 1.92, 1.9, z), "sconce", 1.0, 4.0, yaw=-side * math.pi / 2)
    # Console avec le pistolet (tutoriel : ramasser), bouteille plus loin.
    L.box((1.25, 0.0, -4.9), (1.85, 0.85, -3.6), "wood_dark")
    L.box((1.22, 0.85, -4.95), (1.88, 0.89, -3.55), "marble")
    L.lamp((1.6, 1.15, -4.6), "table", 0.6, 3.0)
    L.pickup((1.55, 0.93, -4.1), "pistol", yaw=1.2)
    L.box((-1.85, 0.0, -13.0), (-1.3, 0.8, -12.2), "wood_dark")
    L.pickup((-1.55, 0.95, -12.6), "bottle", lying=False)
    # Palier du fond : plus large, haut plafond, grande baie sur la ville sous la pluie.
    H2 = 4.2
    L.box((-6.0, -0.5, -37.0), (6.0, 0.0, -28.0), "stone_floor")
    L.box((-6.0, H2, -37.0), (6.0, H2 + 0.3, -28.0), "ceiling")
    L.wall_x(-6.3, -2.0, -28.0, 0.3, H2, "concrete")
    L.wall_x(2.0, 6.3, -28.0, 0.3, H2, "concrete")
    L.box((-2.0, H, -28.15), (2.0, H2, -27.85), "concrete")
    L.wall_z(-37.0, -28.0, -6.15, 0.3, H2, "concrete")
    L.wall_z(-37.0, -28.0, 6.15, 0.3, H2, "concrete")
    L.wall_x(-6.3, 6.3, -37.15, 0.3, H2, "concrete", openings=[(-4.5, 4.5, 0.7, 3.7)])
    L.window_frame_x(-4.5, 4.5, -37.15, 0.7, 3.7, mullions=4)
    L.box((-4.6, 0.0, -36.9), (4.6, 0.45, -36.3), "wood_dark")  # banquette sous la baie
    L.box((-0.5, 0.0, -32.0), (0.5, 1.0, -31.0), "brass")  # jardinière en laiton : couvert central
    L.lamp((-3.5, H2 - 0.05, -30.5), "pendant", 1.4, 7.0)
    L.lamp((3.5, H2 - 0.05, -30.5), "pendant", 1.4, 7.0)
    L.rain((0.0, 9.0, -40.0), (16.0, 12.0, 4.0))
    L.moon = ((0.25, -0.45, 0.86), 0.55)
    # Ennemis : une recrue planquée derrière un pilastre, un tireur et une recrue au fond.
    L.enemy((1.3, 0.0, -16.2), None)
    L.enemy((-3.0, 0.0, -34.0), "pistol", yaw=math.pi + 0.3)
    L.enemy((3.5, 0.0, -35.0), None, yaw=math.pi - 0.4)
    L.shot("A_Spawn", (0.0, 1.62, 1.0), (0.0, 1.5, -10.0))
    L.shot("B_Window", (0.0, 1.62, -26.0), (0.0, 2.0, -40.0))
    L.shot("C_Console", (-1.0, 1.5, -2.0), (1.6, 0.9, -4.3))
    return L


# =====================================================================================
# Niveau 2 : Ascenseur — la cabine s'ouvre sur un hall de marbre et de laiton.
# =====================================================================================
def level_02() -> Level:
    L = Level("Level02Elevator", "2 · L'ASCENSEUR", "Hall du rez-de-chaussée · ils t'attendaient", "pistol")
    L.file_name = "level_02_elevator"
    L.player_pos = (0.0, 0.0, 2.0)
    H = 4.6
    # Cabine d'ascenseur (x −1.3..1.3, z 0.6..3.2).
    L.box((-1.3, -0.5, 0.6), (1.3, 0.0, 3.2), "wood_dark")
    L.box((-1.3, 2.6, 0.6), (1.3, 2.9, 3.2), "brass")
    L.wall_z(0.6, 3.2, -1.45, 0.3, 2.6, "metal_dark")
    L.wall_z(0.6, 3.2, 1.45, 0.3, 2.6, "metal_dark")
    L.wall_x(-1.6, 1.6, 3.35, 0.3, 2.6, "brass")
    L.lamp((0.0, 2.55, 1.9), "strip", 1.0, 4.0)
    # Portes ouvertes (décor) de part et d'autre de l'entrée.
    L.box((-2.4, 0.0, 0.45), (-1.3, 2.6, 0.6), "brass", decorative=True)
    L.box((1.3, 0.0, 0.45), (2.4, 2.6, 0.6), "brass", decorative=True)
    # Hall (x −10..10, z −18..0.6).
    L.box((-10.0, -0.5, -18.0), (10.0, 0.0, 0.6), "marble")
    L.box((-10.0, H, -18.0), (10.0, H + 0.3, 0.6), "ceiling")
    L.wall_x(-10.3, -1.3, 0.75, 0.3, H, "wood_panel")
    L.wall_x(1.3, 10.3, 0.75, 0.3, H, "wood_panel")
    L.box((-1.3, 2.6, 0.6), (1.3, H, 0.9), "wood_panel")
    L.wall_x(-10.3, 10.3, -18.15, 0.3, H, "concrete")
    L.wall_z(-18.0, 0.6, 10.15, 0.3, H, "concrete")
    L.wall_z(-18.0, 0.6, -10.15, 0.3, H, "concrete", openings=[(-15.0, -2.5, 0.5, 4.0)])
    L.window_frame_z(-15.0, -2.5, -10.15, 0.5, 4.0, mullions=5)
    L.rain((-13.0, 9.0, -8.75), (4.0, 12.0, 15.0))
    # Colonnes de béton cerclées de laiton.
    for x in (-5.0, 5.0):
        for z in (-5.0, -11.5):
            L.box((x - 0.45, 0.0, z - 0.45), (x + 0.45, H, z + 0.45), "concrete", split=False)
            L.box((x - 0.48, 1.0, z - 0.48), (x + 0.48, 1.08, z + 0.48), "brass", decorative=True, split=False)
            L.box((x - 0.48, H - 0.4, z - 0.48), (x + 0.48, H - 0.3, z + 0.48), "brass", decorative=True, split=False)
    # Comptoir de réception (couvert des tireurs du fond).
    L.box((-3.5, 0.0, -14.0), (3.5, 1.1, -13.2), "wood_panel")
    L.box((-3.6, 1.1, -14.05), (3.6, 1.16, -13.1), "marble")
    L.box((-3.5, 0.0, -17.85), (3.5, 2.6, -17.6), "bottles", decorative=True)
    L.lamp((0.0, H - 0.6, -13.6), "strip", 1.6, 6.0)
    # Canapés de cuir et tables basses.
    for z in (-6.5, -10.0):
        L.box((6.8, 0.0, z - 1.0), (7.7, 0.45, z + 1.0), "leather")
        L.box((7.7, 0.0, z - 1.0), (8.1, 0.95, z + 1.0), "leather")
    L.box((-8.6, 0.0, -9.5), (-7.6, 0.4, -6.5), "wood_dark")
    L.pickup((-8.1, 0.47, -8.0), "bottle", lying=False)
    for x, z in ((-5.0, -2.0), (5.0, -2.0), (-5.0, -8.25), (5.0, -8.25), (0.0, -6.0), (-5.0, -15.5), (5.0, -15.5)):
        L.lamp((x, H - 0.05, z), "pendant", 1.5, 7.5)
    L.moon = ((0.85, -0.42, 0.2), 0.6)
    # Ennemis.
    L.enemy((0.0, 0.0, -15.5), "pistol", alert=False)
    L.enemy((-7.0, 0.0, -12.5), "shotgun", yaw=math.pi - 0.5)
    L.enemy((7.5, 0.0, -14.0), "pistol", yaw=math.pi + 0.6)
    L.enemy((4.0, 0.0, -3.5), None, yaw=math.pi + 1.2)
    L.shot("A_Spawn", (0.0, 1.62, 2.0), (0.0, 1.4, -10.0))
    L.shot("B_Hall", (8.5, 2.6, 0.0), (-4.0, 0.8, -12.0))
    L.shot("C_Window", (3.0, 1.62, -6.0), (-10.0, 2.0, -9.0))
    return L


# =====================================================================================
# Niveau 3 : Bar — lumière ambrée, bouteilles, grande baie sur la ville sous la pluie.
# =====================================================================================
def level_03() -> Level:
    L = Level("Level03Bar", "3 · LE BAR", "Le Dernier Verre, minuit passé · les bouteilles se lancent aussi")
    L.file_name = "level_03_bar"
    L.player_pos = (-1.0, 0.0, -0.8)
    H = 3.6
    # Salle (x −10..10, z −18..1).
    L.box((-10.0, -0.5, -3.5), (10.0, 0.0, 1.0), "wet_tile")
    L.box((-10.0, -0.5, -18.0), (10.0, 0.0, -3.5), "wood_dark")
    L.box((-10.0, H, -18.0), (10.0, H + 0.3, 1.0), "ceiling")
    L.wall_x(-10.3, 10.3, 1.15, 0.3, H, "concrete")
    L.wall_z(-18.0, 1.0, -10.15, 0.3, H, "wood_panel")
    L.wall_z(-18.0, 1.0, 10.15, 0.3, H, "concrete")
    L.wall_x(-10.3, 10.3, -18.15, 0.3, H, "concrete", openings=[(-8.5, 4.0, 0.8, 3.2)])
    L.window_frame_x(-8.5, 4.0, -18.15, 0.8, 3.2, mullions=6)
    L.rain((-2.0, 9.0, -21.0), (16.0, 12.0, 4.0))
    # Comptoir du bar (x 5.2..6.2, z −15..−3) : façade bois, plateau de marbre, repose-pieds laiton.
    L.box((5.2, 0.0, -15.0), (6.2, 1.1, -3.0), "wood_panel")
    L.box((5.1, 1.1, -15.1), (6.35, 1.16, -2.9), "marble")
    L.box((5.05, 0.18, -15.0), (5.12, 0.24, -3.0), "brass", decorative=True)
    # Étagères de bouteilles rétroéclairées derrière le bar.
    L.box((9.6, 0.9, -15.0), (10.0, 3.0, -3.0), "bottles", decorative=True)
    L.box((9.5, 0.0, -15.0), (10.0, 0.9, -3.0), "wood_dark")
    L.lamp((9.4, 3.2, -6.0), "strip", 1.2, 4.0, yaw=math.pi / 2)
    L.lamp((9.4, 3.2, -12.0), "strip", 1.2, 4.0, yaw=math.pi / 2)
    for z in (-4.5, -9.0, -13.5):
        L.lamp((5.7, H - 0.05, z), "pendant", 1.4, 5.5)
    # Tabourets.
    for z in (-4.0, -6.0, -8.0, -10.0, -12.0, -14.0):
        L.box((4.3, 0.0, z - 0.2), (4.7, 0.75, z + 0.2), "brass", split=False)
    # Banquettes (cuir) le long du mur gauche, tables et lampes de table.
    for z in (-4.0, -8.5, -13.0):
        L.box((-9.9, 0.0, z - 1.4), (-9.2, 1.2, z + 1.4), "leather")
        L.box((-9.2, 0.0, z - 1.4), (-8.6, 0.45, z + 1.4), "leather")
        L.box((-8.0, 0.0, z - 0.6), (-6.9, 0.78, z + 0.6), "wood_dark", split=False)
        L.lamp((-7.45, 0.98, z + 0.3), "table", 1.0, 3.8)
    # Plafonniers de la salle (lumière ambrée diffuse).
    for x in (-5.0, 0.0):
        for z in (-2.5, -8.0, -13.5):
            L.lamp((x, H - 0.05, z), "ceiling", 1.5, 7.5)
    # Tables hautes au centre (couverts).
    for x, z in ((-2.5, -6.5), (1.0, -9.5), (-3.0, -12.5), (0.5, -15.0)):
        L.box((x - 0.45, 0.0, z - 0.45), (x + 0.45, 1.05, z + 0.45), "wood_dark", split=False)
        L.lamp((x, H - 0.05, z), "pendant", 1.0, 5.0)
    # Armes et bouteilles à portée.
    L.box((-2.2, 0.0, -2.6), (-1.2, 0.8, -1.8), "wood_dark", split=False)
    L.pickup((-1.7, 0.86, -2.2), "pistol", yaw=0.4)
    for z in (-3.6, -5.2, -7.4, -11.0):
        L.pickup((5.65, 1.32, z), "bottle", lying=False)
    L.pickup((-2.5, 1.2, -6.3), "bottle", lying=False)
    L.moon = ((0.15, -0.4, 0.9), 0.55)
    # Ennemis.
    L.enemy((8.0, 0.0, -9.0), "pistol", yaw=-math.pi / 2)
    L.enemy((-5.0, 0.0, -10.5), None, yaw=math.pi + 0.5)
    L.enemy((2.5, 0.0, -12.0), None, yaw=math.pi)
    L.enemy((-6.5, 0.0, -16.0), "pistol", yaw=math.pi + 0.3)
    L.enemy((1.5, 0.0, -16.5), "shotgun", yaw=math.pi)
    L.shot("A_Spawn", (-1.0, 1.62, -0.8), (0.0, 1.3, -10.0))
    L.shot("B_Bar", (2.5, 1.7, -2.0), (7.0, 1.3, -12.0))
    L.shot("C_Window", (0.0, 1.62, -9.0), (-3.0, 2.0, -20.0))
    return L


def main() -> None:
    for build in (level_01, level_02, level_03):
        level = build()
        print("écrit :", level.write().relative_to(ROOT))


if __name__ == "__main__":
    main()
