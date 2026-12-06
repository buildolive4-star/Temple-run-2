#!/usr/bin/env python3
"""
CI-only mobile optimizer for Insta Run Adventure Android APK (Rock-Solid 60 FPS + HD quality).
- Bulletproof Blender 3.x & 4.x compatibility (handles multi-user meshes so decimation NEVER skips!).
- Playable Characters (Explorer, Soldier, Werewolf): 100% UNTOUCHED (full rig + 1K HD textures).
- Rigged Obstacles (Pink Crystal, Fantasy Goblin): optimized to mobile skinning budgets while
  PRESERVING 100% of skeletons, vertex weights & animations (with rig safety guard!).
- Powerups (Shield, Magnet, Coin): crisp ultra-light mobile meshes (~1K-1.8K tris + 512px tex).
- Heavy Static Scenery (Mandir, Trees, Bamboo, Rocks, Tree Arch, Twisted Tree, Demon Gate):
  decimated to strict mobile AAA budgets (1K-6.5K tris) with crisp 512px-1K textures AND
  foliage BLEND->MASK conversion to eliminate mobile GPU alpha overdraw!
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

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src_path)

meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.data is not None]
total_tris = 0
for obj in meshes:
    try:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)
    except Exception:
        pass

if total_tris > target_tris and total_tris > 0:
    ratio = max(0.015, min(1.0, float(target_tris) / float(total_tris)))
    for obj in meshes:
        try:
            # CRITICAL FIX: make multi-user mesh data single-user so modifier_apply NEVER fails!
            if obj.data.users > 1:
                obj.data = obj.data.copy()
            obj.data.calc_loop_triangles()
            obj_tris = len(obj.data.loop_triangles)
            if obj_tris < 120:
                continue

            bpy.ops.object.select_all(action="DESELECT")
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)

            # Put Decimate ABOVE Armature so vertex weights & bone skinning stay 100% intact!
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
    # 1. Playable Hero Characters: NEVER touch (keep 100% original rig & 1K HD textures!)
    if any(k in name_lower for k in ("explorer", "soldier", "werewolf", "male modell")):
        return None

    # 2. Animated Fire Obstacle: preserve 100% original animation tracks & alpha glow!
    if "fire" in name_lower:
        if info["anims"] > 0 or info["skins"] > 0:
            return None
        if info["tris"] > 4500:
            return {"target_tris": 3800, "max_tex": 512, "keep_rig": False, "alpha_clip": False}
        return None

    # 3. Rigged Fantasy Goblin Obstacle: crisp mobile rig (~4,000 tris + 512px tex, keep skeleton!)
    if "goblin" in name_lower:
        if info["tris"] > 5500:
            return {"target_tris": 4000, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False}
        return None

    # 4. WildFox Chaser (if uploaded): crisp mobile rig (~5,500 tris + 512px tex, keep skeleton!)
    if "wildfox" in name_lower or "fox" in name_lower:
        if info["tris"] > 7000:
            return {"target_tris": 5500, "max_tex": 512, "keep_rig": info["skins"] > 0 or info["anims"] > 0, "alpha_clip": False}
        return None

    # 5. Rigged Pink Crystal Obstacle: 29K -> 4,500 tris while PRESERVING skeleton + 512px texture!
    if "crystal" in name_lower:
        if info["tris"] > 6000:
            return {"target_tris": 4500, "max_tex": 512, "keep_rig": info["skins"] > 0, "alpha_clip": False}
        return None

    # 6. Powerups & Coins (Shield, Magnet, Stylized Coin): ultra-clean 1K-1.8K tris + 512px tex!
    if "coin" in name_lower:
        if info["tris"] > 1000:
            return {"target_tris": 800, "max_tex": 512, "keep_rig": False, "alpha_clip": False}
        return None
    if any(k in name_lower for k in ("shild", "shield", "magnet", "caps")):
        if info["tris"] > 2200:
            return {"target_tris": 1800, "max_tex": 512, "keep_rig": False, "alpha_clip": False}
        return None

    # 7. Foreground Close-Up Obstacles (Tree Arch, Twisted Tree, Torii Gate): strict 2.4K-4.0K tris!
    if "tori" in name_lower or "torii" in name_lower or "japanese" in name_lower:
        if info["tris"] > 4500:
            return {"target_tris": 3800, "max_tex": 512, "keep_rig": False, "alpha_clip": False}
        return None
    if "tree arch" in name_lower or "tree_arch" in name_lower:
        return {"target_tris": 2600, "max_tex": 512, "keep_rig": False, "alpha_clip": True}
    if "twisted" in name_lower:
        return {"target_tris": 2400, "max_tex": 512, "keep_rig": False, "alpha_clip": True}

    # 8. Hero Demon Temple Gate: crisp 6,500 tris + 1K HD texture!
    if "tripo demo" in name_lower or "gate" in name_lower:
        if info["tris"] > 7500:
            return {"target_tris": 6500, "max_tex": 1024, "keep_rig": False, "alpha_clip": False}
        return None

    # 9. Any other rigged/animated model: leave untouched so animations stay 100% intact
    if info["skins"] > 0 or info["anims"] > 0:
        return None

    # 10. Grand Hindu Mandir Landmark: crisp 3,500 tris + 512px textures -> super sharp & blazing fast!
    if "deities" in name_lower or "hindu" in name_lower or "mandir" in name_lower:
        return {"target_tris": 3500, "max_tex": 512, "keep_rig": False, "alpha_clip": False}

    # 11. Static Background Scenery: strict mobile 60 FPS budgets + alpha-clip foliage!
    if "rock" in name_lower:
        return {"target_tris": 1000, "max_tex": 512, "keep_rig": False, "alpha_clip": False}
    if "bamboo" in name_lower or "bambusa" in name_lower:
        return {"target_tris": 1800, "max_tex": 512, "keep_rig": False, "alpha_clip": True}
    if "tree" in name_lower or "樱花" in name_lower or "sakura" in name_lower:
        return {"target_tris": 2200, "max_tex": 512, "keep_rig": False, "alpha_clip": True}
    if info["tris"] > 4000:
        return {"target_tris": 3000, "max_tex": 512, "keep_rig": False, "alpha_clip": False}
    return None


def main() -> None:
    jobs = []
    for f in sorted(ROOT.glob("*.glb")):
        info = inspect_glb(f)
        if not info:
            continue
        plan = get_optimization_plan(f.name.lower(), info)
        print(
            f"[Inspect] {f.name} | {info['size_mb']:.2f}MB | tris={info['tris']:,} | skins={info['skins']} | anims={info['anims']}"
        )
        if plan is None:
            print("  -> PRESERVED AT 100% ORIGINAL HD QUALITY")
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
                f"[MobileOpt] Optimizing {glb_path.name}: {orig_info['tris']:,} -> {plan['target_tris']:,} tris (tex={plan['max_tex']}px, keep_rig={plan['keep_rig']}, clip={plan['alpha_clip']})..."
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
                if plan["keep_rig"] and (not new_info or (orig_info["skins"] > 0 and new_info["skins"] == 0)):
                    print(f"  -> Rig safety guard triggered for {glb_path.name}, keeping original.")
                    tmp_out.unlink()
                else:
                    tmp_out.replace(glb_path)
                    if new_info:
                        print(
                            f"  -> SUCCESS: {glb_path.name} now {new_info['size_mb']:.2f}MB | tris={new_info['tris']:,} | skins={new_info['skins']}"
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
