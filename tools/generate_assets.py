#!/usr/bin/env python3
"""Generate first-pass WILD HUNTER low-poly GLB assets.

Requires: pip install trimesh
Run from repository root: python tools/generate_assets.py
"""
from pathlib import Path
import math
import trimesh

ROOT = Path(__file__).resolve().parents[1] / "assets" / "generated"
WEAPONS = ROOT / "weapons"
SKINS = ROOT / "skins"
ATTACHMENTS = ROOT / "attachments"
ANIMALS = ROOT / "animals"
ENV = ROOT / "environment"

PALETTE = {
    "black": (30, 34, 39, 255), "steel": (95, 108, 119, 255),
    "wood": (112, 72, 43, 255), "dark": (18, 22, 25, 255),
    "green": (54, 86, 54, 255), "gold": (190, 145, 48, 255),
    "white": (220, 225, 222, 255), "blue": (54, 104, 145, 255),
    "copper": (160, 88, 52, 255), "sand": (170, 145, 99, 255),
    "purple": (91, 67, 130, 255), "red": (145, 57, 48, 255),
    "fur": (130, 91, 60, 255), "lightfur": (183, 148, 106, 255),
    "hoof": (48, 42, 36, 255), "leaf": (55, 103, 57, 255),
    "bark": (91, 62, 42, 255), "rock": (100, 105, 103, 255),
}

def mat(name):
    return PALETTE[name]

def box(scene, name, size, pos, color, subdivisions=None):
    mesh = trimesh.creation.box(extents=size)
    mesh.apply_translation(pos)
    mesh.visual.face_colors = mat(color)
    scene.add_geometry(mesh, node_name=name, geom_name=name)

def sphere(scene, name, scale, pos, color, ico=2):
    mesh = trimesh.creation.icosphere(subdivisions=ico, radius=1)
    mesh.apply_scale(scale)
    mesh.apply_translation(pos)
    mesh.visual.face_colors = mat(color)
    scene.add_geometry(mesh, node_name=name, geom_name=name)

def cylinder(scene, name, radius, height, pos, color, axis="z", sections=12):
    mesh = trimesh.creation.cylinder(radius=radius, height=height, sections=sections)
    if axis == "x":
        mesh.apply_transform(trimesh.transformations.rotation_matrix(math.pi/2, [0, 1, 0]))
    elif axis == "y":
        pass
    mesh.apply_translation(pos)
    mesh.visual.face_colors = mat(color)
    scene.add_geometry(mesh, node_name=name, geom_name=name)

def export(scene, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    scene.export(path)
    print(f"created {path.relative_to(ROOT.parent.parent)}")

def rifle_scene(accent="steel", body="black", wood="wood"):
    s = trimesh.Scene()
    # Rifle longitudinal axis is X for an easy, readable preview.
    box(s, "receiver", (0.95, 0.18, 0.20), (0.0, 0.0, 0.0), body)
    box(s, "upper_rail", (0.75, 0.055, 0.055), (0.02, 0.13, 0.0), accent)
    box(s, "handguard", (0.72, 0.14, 0.15), (0.78, -0.01, 0.0), body)
    cylinder(s, "barrel", 0.045, 0.95, (1.58, 0.0, 0.0), accent, "x")
    box(s, "stock", (0.60, 0.16, 0.19), (-0.78, -0.01, 0.0), wood)
    box(s, "grip", (0.17, 0.28, 0.14), (-0.12, -0.19, 0.0), body)
    box(s, "magazine", (0.18, 0.32, 0.13), (0.25, -0.22, 0.0), accent)
    box(s, "trigger_guard", (0.20, 0.035, 0.035), (-0.02, -0.17, 0.0), accent)
    # Scope and rings
    cylinder(s, "scope_tube", 0.075, 0.55, (0.12, 0.27, 0.0), accent, "x")
    cylinder(s, "scope_front", 0.105, 0.09, (0.40, 0.27, 0.0), body, "x")
    cylinder(s, "scope_rear", 0.09, 0.08, (-0.16, 0.27, 0.0), body, "x")
    return s

def make_animals():
    # Generic quadruped silhouette assembled from low-poly volumes.
    specs = [
        ("deer_whitetail", "fur", 1.00, "lightfur"),
        ("boar_wild", "dark", 0.86, "steel"),
        ("fox_red", "copper", 0.58, "white"),
        ("hare_brown", "lightfur", 0.38, "fur"),
        ("elk", "fur", 1.25, "wood"),
        ("wolf_gray", "steel", 0.78, "white"),
        ("stag_albino", "white", 1.05, "white"),
        ("fox_silver", "steel", 0.58, "white"),
    ]
    for animal, coat, scale, accent in specs:
        s = trimesh.Scene()
        # Local animal length follows X; legs extend down from body.
        sphere(s, "torso", (0.62*scale, 0.30*scale, 0.34*scale), (0, 0.72*scale, 0), coat, 2)
        sphere(s, "chest", (0.25*scale, 0.34*scale, 0.32*scale), (0.36*scale, 0.72*scale, 0), accent, 1)
        sphere(s, "head", (0.22*scale, 0.23*scale, 0.22*scale), (0.66*scale, 0.91*scale, 0), coat, 2)
        # Four legs
        for x in (-0.36, 0.36):
            for z in (-0.19, 0.19):
                box(s, f"leg_{x}_{z}", (0.12*scale, 0.53*scale, 0.12*scale),
                    (x*scale, 0.30*scale, z*scale), coat)
                box(s, f"hoof_{x}_{z}", (0.14*scale, 0.08*scale, 0.14*scale),
                    (x*scale, 0.035*scale, z*scale), "hoof")
        sphere(s, "tail", (0.17*scale, 0.10*scale, 0.11*scale), (-0.60*scale, 0.78*scale, 0), accent, 1)
        if animal in ("deer_whitetail", "elk", "stag_albino"):
            for z in (-0.10, 0.10):
                cylinder(s, f"antler_{z}", 0.025*scale, 0.48*scale,
                         (0.68*scale, 1.20*scale, z*scale), "gold" if animal == "stag_albino" else "wood", "y", 6)
                cylinder(s, f"antler_tip_{z}", 0.018*scale, 0.25*scale,
                         (0.78*scale, 1.39*scale, z*scale), "gold" if animal == "stag_albino" else "wood", "y", 6)
        if animal in ("fox_red", "fox_silver", "wolf_gray"):
            sphere(s, "muzzle", (0.23*scale, 0.10*scale, 0.12*scale),
                   (0.82*scale, 0.86*scale, 0), accent, 1)
        export(s, ANIMALS / f"{animal}.glb")

def make_accessories():
    # Standalone modular geometry; final socket transforms are tuned in Godot.
    s = trimesh.Scene()
    cylinder(s, "suppressor_body", 0.075, 0.34, (0, 0, 0), "dark", "x")
    cylinder(s, "suppressor_cap", 0.082, 0.035, (0.18, 0, 0), "steel", "x")
    export(s, ATTACHMENTS / "suppressor_basic.glb")

    s = trimesh.Scene()
    cylinder(s, "muzzle_brake", 0.085, 0.16, (0, 0, 0), "steel", "x")
    for x in (-0.045, 0.045):
        box(s, f"brake_port_{x}", (0.035, 0.06, 0.16), (x, 0, 0), "dark")
    export(s, ATTACHMENTS / "muzzle_brake.glb")

    for name, color, length, radius in [
        ("scope_precision", "steel", 0.55, 0.09),
        ("scope_scout", "green", 0.42, 0.075),
    ]:
        s = trimesh.Scene()
        cylinder(s, "optic_tube", radius, length, (0, 0, 0), color, "x")
        cylinder(s, "optic_front", radius*1.35, 0.08, (length/2, 0, 0), "dark", "x")
        cylinder(s, "optic_rear", radius*1.2, 0.07, (-length/2, 0, 0), "dark", "x")
        box(s, "mount", (0.18, 0.10, 0.10), (0, -0.12, 0), "steel")
        export(s, ATTACHMENTS / f"{name}.glb")

    for name, color, length, radius in [
        ("barrel_long", "steel", 0.80, 0.045),
        ("barrel_light", "gold", 0.58, 0.04),
    ]:
        s = trimesh.Scene()
        cylinder(s, "barrel", radius, length, (0, 0, 0), color, "x")
        export(s, ATTACHMENTS / f"{name}.glb")

    for name, color, shape in [
        ("stock_stable", "wood", (0.48, 0.18, 0.20)),
        ("stock_light", "green", (0.42, 0.13, 0.16)),
    ]:
        s = trimesh.Scene()
        box(s, "stock", shape, (0, 0, 0), color)
        box(s, "buttpad", (0.06, shape[1]*1.1, shape[2]*1.1), (-shape[0]/2, 0, 0), "dark")
        export(s, ATTACHMENTS / f"{name}.glb")

    for name, color in [("charm_luck", "purple"), ("trophy_token", "gold")]:
        s = trimesh.Scene()
        cylinder(s, "charm_ring", 0.10, 0.035, (0, 0.12, 0), color, "z", 10)
        sphere(s, "charm_core", (0.10, 0.10, 0.07), (0, 0, 0), color, 2)
        export(s, ATTACHMENTS / f"{name}.glb")

def make_environment():
    s = trimesh.Scene()
    box(s, "ground", (12, 0.18, 30), (0, -0.12, -8), "green")
    for i, (x, z, h) in enumerate([
        (-4, -4, 4), (-5, -10, 5), (4, -6, 4.5), (5, -14, 5),
        (-3, -19, 4), (3, -23, 5), (-5, -27, 4.5), (5, -2, 4)
    ]):
        cylinder(s, f"tree_trunk_{i}", 0.22, h, (x, h/2, z), "bark", "y", 7)
        sphere(s, f"tree_crown_{i}", (1.25, 1.7, 1.25), (x, h+0.6, z), "leaf", 1)
    for i, (x, z) in enumerate([(-2, -8), (2, -12), (-1, -20), (1, -25)]):
        sphere(s, f"rock_{i}", (0.6, 0.35, 0.5), (x, 0.15, z), "rock", 1)
    export(s, ENV / "forest_clearing_blockout.glb")

def make_skins():
    skins = {
        "default_carbon": ("steel", "black", "wood"),
        "woodland_camo": ("green", "green", "wood"),
        "gilded": ("gold", "black", "gold"),
        "lucky_violet": ("purple", "dark", "purple"),
        "arctic": ("white", "blue", "white"),
        "shadow": ("dark", "dark", "black"),
        "copperhead": ("copper", "black", "wood"),
        "sentinel": ("steel", "green", "black"),
        "digital_camo": ("green", "steel", "green"),
        "obsidian": ("purple", "dark", "dark"),
        "sandstorm": ("sand", "sand", "wood"),
        "neon": ("blue", "dark", "purple"),
    }
    for name, (accent, body, wood) in skins.items():
        export(rifle_scene(accent, body, wood), SKINS / f"{name}.glb")

def main():
    for folder in (WEAPONS, SKINS, ATTACHMENTS, ANIMALS, ENV):
        folder.mkdir(parents=True, exist_ok=True)
    export(rifle_scene(), WEAPONS / "sniper_base.glb")
    make_skins()
    make_accessories()
    make_animals()
    make_environment()
    print("WILD HUNTER first-pass asset generation complete.")

if __name__ == "__main__":
    main()

# Generator revision: trigger first GitHub Actions asset build.

# Build trigger after adding SciPy dependency.

# Trigger build with rebase-safe asset publishing.
