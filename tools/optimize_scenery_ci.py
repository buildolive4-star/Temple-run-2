#!/usr/bin/env python3
"""
CI-only ultra-smooth 60 FPS mobile optimizer for Insta Run Adventure Android APK.
- Bulletproof Blender 3.x & 4.x compatibility (handles multi-user meshes & joins multi-mesh static props).
- Tightens EVERY single GLB (including heavy 18K-29K skinned characters/obstacles and 20-mesh fire/shield props)
  to true mobile AAA poly & VRAM budgets while keeping 100% of rigs, animations, and crisp PBR textures!
- Converts foliage BLEND->CLIP and compresses opaque textures cleanly so Adreno/Mali GPUs lock 60 FPS.
"""
import json
import struct
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

BLENDER_SCRIPT = r'''
import bpy
import sys

argv = sys.argv[sys.argv.index("--") + 1:]
src_path = argv[0]
dst_path = argv[1]
target_tris = int(argv[2])
max_tex_size = int(argv[3])
keep_rig = (argv[4] == "1")
alpha_to_clip = (argv[5] == "1")
join_static = (argv[6] == "1")
use_jpeg = (argv[7] == "1")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src_path)

meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.data is not None]

# Join multi-mesh static props (e.g. 9-mesh Shield) into ONE single draw call!
if join_static and (not keep_rig) and len(meshes) > 1:
    try:
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            if o.data.users > 1:
                o.data = o.data.copy()
            o.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.join()
        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.data is not None]
        print(f"[MobileOpt] Joined static meshes -> {len(meshes)} mesh(es)")
    except Exception as je:
        print(f"[MobileOpt] Join note: {je}")

total_tris = 0
for obj in meshes:
    try:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)
    except Exception:
        pass

if total_tris > target_tris and total_tris > 0:
    ratio = max(0.012, min(1.0, float(target_tris) / float(total_tris)))
    for obj in meshes:
        try:
            if obj.data.users > 1:
                obj.data = obj.data.copy()
            obj.data.calc_loop_triangles()
            obj_tris = len(obj.data.loop_triangles)
            if obj_tris < 100:
                continue

            bpy.ops.object.select_all(action="DESELECT")
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)

            mod = obj.modifiers.new(name="MobileDecimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            if keep_rig and len(obj.modifiers) > 1:
                try:
                    bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
                except Exception:
                    pass
            try:
                bpy.ops.object.modifier_apply(modifier=mod.name)
            except Exception as apply_err:
                print(f"[MobileOpt] modifier_apply fallback on {obj.name}: {apply_err}")
                if not keep_rig:
                    bpy.ops.object.convert(target="MESH")
            obj.select_set(False)
        except Exception as e:
            print(f"[MobileOpt] Mesh decimate warning on {obj.name}: {e}")

# Convert alpha-blended foliage (bamboo/leaves) to alpha clip (MASK) to prevent mobile GPU overdraw!
if alpha_to_clip:
    for mat in bpy.data.materials:
        try:
            if hasattr(mat, "blend_method") and mat.blend_method == "BLEND":
                mat.blend_method = "CLIP"
                if hasattr(mat, "alpha_threshold"):
                    mat.alpha_threshold = 0.48
        except Exception:
            pass

# Resize heavy textures cleanly to max_tex_size
if max_tex_size > 0:
    for img in bpy.data.images:
        try:
            w, h = img.size[0], img.size[1]
            if w > max_tex_size or h > max_tex_size:
                scale = min(float(max_tex_size) / float(w), float(max_tex_size) / float(h))
                nw = max(64, int(round(w * scale)))
                nh = max(64, int(round(h * scale)))
                img.scale(nw, nh)
                img.pack()
        except Exception as e:
            print(f"[MobileOpt] Texture resize note: {e}")

after_tris = 0
for obj in meshes:
    try:
        obj.data.calc_loop_triangles()
        after_tris += len(obj.data.loop_triangles)
    except Exception:
        pass

print(f"[MobileOpt] {src_path}: {total_tris:,} -> {after_tris:,} tris | max_tex={max_tex_size} | keep_rig={keep_rig}")

img_fmt = "JPEG" if use_jpeg else "AUTO"
exported = False
for kwargs in (
    dict(
        filepath=dst_path,
        export_format="GLB",
        export_apply=(not keep_rig),
        export_skins=keep_rig,
        export_animations=keep_rig,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format=img_fmt,
        export_jpeg_quality=85,
    ),
    dict(
        filepath=dst_path,
        export_format="GLB",
        export_apply=(not keep_rig),
        export_skins=keep_rig,
        export_animations=keep_rig,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    ),
    dict(
        filepath=dst_path,
        export_format="GLB",
        export_apply=(not keep_rig),
        export_skins=keep_rig,
        export_animations=keep_rig,
    ),
):
    try:
        bpy.ops.export_scene.gltf(**kwargs)
        exported = True
        break
    except Exception as ex:
        print(f"[MobileOpt] Export attempt note: {ex}")

if not exported:
    sys.exit(2)
'''


def inspect_glb(path: Path):
    data = path.read_bytes()
    if len(data) < 24 or data[:4] != b"glTF":
        return None
    jlen = struct.unpack_from("<I", data, 12)[0]
    g = json.loads(data[20 : 20 + jlen].decode("utf-8"))
    accs = g.get("accessors", [])
    tris = 0
    for m in g.get("meshes", []):
        for pr in m.get("primitives", []):
            ii = pr.get("indices")
            if ii is not None:
                tris += accs[ii].get("count", 0) // 3
    skins = len(g.get("skins", []))
    anims = len(g.get("animations", []))
    return {"tris": tris, "skins": skins, "anims": anims, "size_mb": len(data) / 1048576.0}


def get_optimization_plan(name_lower: str, info: dict):
    # 1. Playable Heroes: preserve Fantasy Character untouched (already ultra-light 1.64MB with clean baked A-Pose rig!)
    if any(k in name_lower for k in ("fantasy character", "fantasy_character")):
        if info["size_mb"] <= 2.5:
            return None
        return {"target_tris": 8000, "max_tex": 1024, "keep_rig": True, "alpha_clip": False, "join": False, "jpeg": True}

    if any(k in name_lower for k in ("soldier", "explorer", "male modell")):
        if info["tris"] > 7200 or info["size_mb"] > 1.8:
            return {"target_tris": 6200, "max_tex": 1024, "keep_rig": True, "alpha_clip": False, "join": False, "jpeg": True}
        return None

    # 2. Werewolf / WildFox Chaser: 19K -> 3,400 tris + 512px tex, keep 100% skeleton!
    if any(k in name_lower for k in ("werewolf", "wildfox", "wolf", "fox")):
        if info["tris"] > 4200 or info["size_mb"] > 1.0:
            return {"target_tris": 3400, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False, "join": False, "jpeg": True}
        return None

    # 3. Animated Fire Obstacle: keep animations & alpha glow, compress 7 huge textures to 256px + 2,200 tris!
    if "fire" in name_lower:
        return {"target_tris": 2200, "max_tex": 256, "keep_rig": True, "alpha_clip": False, "join": False, "jpeg": False}

    # 4. Rigged Fantasy Goblin Obstacle: 9.5K -> 2,600 tris + 512px tex, keep 100% Mixamo skeleton!
    if "goblin" in name_lower:
        return {"target_tris": 2600, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False, "join": False, "jpeg": True}

    # 5. Rigged Pink Crystal Obstacle: 29K -> 2,200 tris + 512px tex, keep 100% skeleton!
    if "crystal" in name_lower:
        return {"target_tris": 2200, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False, "join": False, "jpeg": True}

    # 6. Powerups & Coins (Shield/2X/Boost/Revive use crisp glowing PNG stickers; Coin & Magnet use ultra-light 3D!)
    if "coin" in name_lower:
        if info["tris"] > 600 or info["size_mb"] > 0.2:
            return {"target_tris": 450, "max_tex": 256, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
        return None
    if "magnet" in name_lower:
        if info["tris"] > 500:
            return {"target_tris": 400, "max_tex": 256, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
        return None

    # 7. Foreground Close-Up Obstacles: strict 1.3K-1.8K tris + 512px textures!
    if "tori" in name_lower or "torii" in name_lower or "japanese" in name_lower:
        return {"target_tris": 1600, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
    if "tree arch" in name_lower or "tree_arch" in name_lower:
        return {"target_tris": 1400, "max_tex": 512, "keep_rig": False, "alpha_clip": True, "join": True, "jpeg": False}
    if "twisted" in name_lower:
        return {"target_tris": 1300, "max_tex": 512, "keep_rig": False, "alpha_clip": True, "join": True, "jpeg": False}

    # 8. Hero Demon Temple Gate: crisp 3,200 tris + 512px texture!
    if "tripo demo" in name_lower or "gate" in name_lower:
        return {"target_tris": 3200, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}

    # 9. Grand Hindu Mandir Landmark: crisp 2,200 tris + 512px texture!
    if "deities" in name_lower or "hindu" in name_lower or "mandir" in name_lower:
        return {"target_tris": 2200, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}

    # 10. Ice Kingdom 3D Models: ultra-clean 60 FPS mobile budgets!
    if "ice_path" in name_lower:
        return {"target_tris": 1800, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
    if "ice_arch" in name_lower:
        return {"target_tris": 2400, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
    if "ice_crystal" in name_lower:
        return {"target_tris": 1600, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
    if "ice_dragon" in name_lower:
        return {"target_tris": 3200, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False, "join": True, "jpeg": True}
    if "snowy_pine" in name_lower or "snowy_ice_tree" in name_lower:
        return {"target_tris": 1350, "max_tex": 512, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}

    # 11. Static Background Scenery: ultra-light 60 FPS budgets!
    if "rock" in name_lower:
        return {"target_tris": 600, "max_tex": 256, "keep_rig": False, "alpha_clip": False, "join": True, "jpeg": True}
    if "bamboo" in name_lower or "bambusa" in name_lower:
        return {"target_tris": 1200, "max_tex": 512, "keep_rig": False, "alpha_clip": True, "join": True, "jpeg": False}
    if "tree" in name_lower or "樱花" in name_lower or "sakura" in name_lower:
        return {"target_tris": 1300, "max_tex": 512, "keep_rig": False, "alpha_clip": True, "join": True, "jpeg": False}

    if info["tris"] > 2500 or info["size_mb"] > 1.0:
        return {"target_tris": 2000, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False, "join": False, "jpeg": True}
    return None


def main() -> None:
    jobs = []
    glb_files = sorted(ROOT.glob("*.glb"))
    ice_dir = ROOT / "assets" / "ice_world"
    if ice_dir.exists():
        glb_files.extend(sorted(ice_dir.glob("*.glb")))
    for f in glb_files:
        info = inspect_glb(f)
        if not info:
            continue
        plan = get_optimization_plan(f.name.lower(), info)
        print(
            f"[Inspect] {f.name} | {info['size_mb']:.2f}MB | tris={info['tris']:,} | skins={info['skins']} | anims={info['anims']}"
        )
        if plan is None:
            print("  -> ALREADY ULTRA-LIGHT")
        else:
            jobs.append((f, info, plan))

    if not jobs:
        return

    with tempfile.NamedTemporaryFile("w", suffix=".py", delete=False) as tf:
        tf.write(BLENDER_SCRIPT)
        script_path = Path(tf.name)

    try:
        for glb_path, orig_info, plan in jobs:
            tmp_out = glb_path.with_suffix(".opt.glb")
            print(
                f"[MobileOpt] Optimizing {glb_path.name}: {orig_info['tris']:,} -> {plan['target_tris']:,} tris (tex={plan['max_tex']}px, rig={plan['keep_rig']}, join={plan['join']})..."
            )
            res = subprocess.run(
                [
                    "blender",
                    "--background",
                    "--python",
                    str(script_path),
                    "--",
                    str(glb_path),
                    str(tmp_out),
                    str(plan["target_tris"]),
                    str(plan["max_tex"]),
                    "1" if plan["keep_rig"] else "0",
                    "1" if plan["alpha_clip"] else "0",
                    "1" if plan["join"] else "0",
                    "1" if plan["jpeg"] else "0",
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            if res.stdout:
                for line in res.stdout.splitlines():
                    if "[MobileOpt]" in line:
                        print("  ", line)
            if res.returncode == 0 and tmp_out.exists() and tmp_out.stat().st_size > 1000:
                new_info = inspect_glb(tmp_out)
                if plan["keep_rig"] and (not new_info or (orig_info["skins"] > 0 and new_info["skins"] == 0) or (orig_info["anims"] > 0 and new_info["anims"] == 0)):
                    print(f"  -> Rig/Anim safety guard triggered for {glb_path.name}, keeping original.")
                    tmp_out.unlink()
                else:
                    tmp_out.replace(glb_path)
                    if new_info:
                        print(
                            f"  -> SUCCESS: {glb_path.name} now {new_info['size_mb']:.2f}MB | tris={new_info['tris']:,} | skins={new_info['skins']} | anims={new_info['anims']}"
                        )
            else:
                print(f"  -> WARNING: Blender returned {res.returncode} for {glb_path.name}, keeping original.")
                if res.stderr:
                    print("  -> STDERR:", res.stderr[-500:])
                if tmp_out.exists():
                    tmp_out.unlink()
    finally:
        if script_path.exists():
            script_path.unlink()


if __name__ == "__main__":
    main()
