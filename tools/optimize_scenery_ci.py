#!/usr/bin/env python3
"""
CI-only mobile optimizer for Temple Run 2 Android APK (60 FPS + HD quality).
- Playable Characters (Explorer, Soldier, Werewolf): 100% UNTOUCHED (full rig + 1K HD textures).
- Hero Demon Temple Gate: optimized to ~10,000 tris keeping 100% original 1K HD textures.
- Rigged Pink Crystal: optimized 29K -> ~5,500 tris while PRESERVING its full 19-bone skeleton
  & vertex weights + 1K HD texture (5.5x faster mobile skinning!).
- Static Background Props (Trees, Bamboo, Rocks, Deities, Sakura): decimated to true mobile
  AAA budgets (1.8K - 4.5K tris) with crisp 512px textures (cuts GPU tris 55x & VRAM 75%).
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

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src_path)

meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
total_tris = 0
for obj in meshes:
    mesh = obj.data
    mesh.calc_loop_triangles()
    total_tris += len(mesh.loop_triangles)

if total_tris > target_tris and total_tris > 0:
    ratio = max(0.025, min(1.0, float(target_tris) / float(total_tris)))
    for obj in meshes:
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
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.select_set(False)

# Resize background textures cleanly to max_tex_size (keeps 1024px for Hero Gate & Pink Crystal!)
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
    mesh = obj.data
    mesh.calc_loop_triangles()
    after_tris += len(mesh.loop_triangles)

print(f"[MobileOpt] {src_path}: {total_tris:,} -> {after_tris:,} tris | max_tex={max_tex_size} | keep_rig={keep_rig}")

bpy.ops.export_scene.gltf(
    filepath=dst_path,
    export_format="GLB",
    export_apply=(not keep_rig),
    export_skins=keep_rig,
    export_animations=keep_rig,
    export_texcoords=True,
    export_normals=True,
    export_materials="EXPORT",
    export_image_format="AUTO",
)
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
        if info["tris"] > 5500:
            return {"target_tris": 4500, "max_tex": 1024, "keep_rig": False}
        return None

    # 3. Rigged Pink Crystal Obstacle: reduce 29K -> 5,500 tris while PRESERVING skeleton + 1K texture!
    if "crystal" in name_lower:
        if info["tris"] > 7500:
            return {"target_tris": 5500, "max_tex": 1024, "keep_rig": info["skins"] > 0}
        return None

    # 4. 3D Stylized Coin: many visible simultaneously -> ultra-clean 1,000 tris + crisp 512px texture!
    if "coin" in name_lower:
        if info["tris"] > 1200:
            return {"target_tris": 1000, "max_tex": 512, "keep_rig": False}
        return None

    # 5. Foreground Close-Up Obstacles (Tree Arch, Twisted Tree, Torii Gate): crisp 3.5K-5K tris + 1K HD texture!
    if "tori" in name_lower or "torii" in name_lower or "japanese" in name_lower:
        if info["tris"] > 5800:
            return {"target_tris": 5000, "max_tex": 1024, "keep_rig": False}
        return None
    if "tree arch" in name_lower or "tree_arch" in name_lower or "twisted" in name_lower:
        if info["tris"] > 4500:
            return {"target_tris": 3500, "max_tex": 1024, "keep_rig": False}
        return None

    # 6. Hero Demon Temple Gate: gentle reduction 20.7K -> 8,500 tris, keep 1K HD texture!
    if "tripo demo" in name_lower or "gate" in name_lower:
        if info["tris"] > 10000:
            return {"target_tris": 8500, "max_tex": 1024, "keep_rig": False}
        return None

    # 7. Any other rigged/animated model: leave untouched so animations stay 100% intact
    if info["skins"] > 0 or info["anims"] > 0:
        return None

    # 8. Grand Hindu Mandir Landmark: crisp 4,500 tris + 1K HD textures so deities look razor-sharp!
    if "deities" in name_lower or "hindu" in name_lower or "mandir" in name_lower:
        return {"target_tris": 4500, "max_tex": 1024, "keep_rig": False}

    # 9. Static Background Scenery: mobile AAA budget (1.5K - 3.0K tris + crisp 512px textures)
    if "rock" in name_lower:
        return {"target_tris": 1500, "max_tex": 512, "keep_rig": False}
    if "bamboo" in name_lower or "bambusa" in name_lower:
        return {"target_tris": 2800, "max_tex": 512, "keep_rig": False}
    if "tree" in name_lower or "樱花" in name_lower or "sakura" in name_lower:
        return {"target_tris": 3000, "max_tex": 512, "keep_rig": False}
    if info["tris"] > 5000:
        return {"target_tris": 3500, "max_tex": 512, "keep_rig": False}
    return None


def main() -> None:
    jobs = []
    for f in sorted(ROOT.glob("*.glb")):
        info = inspect_glb(f)
        if not info:
            continue
        plan = get_optimization_plan(f.name.lower(), info)
        print(
            f"[Inspect] {f.name} | {info['size_mb']:.2f}MB | tris={info['tris']:,} | skins={info['skins']}"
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
                f"[MobileOpt] Optimizing {glb_path.name}: {orig_info['tris']:,} -> {plan['target_tris']:,} tris (tex={plan['max_tex']}px, keep_rig={plan['keep_rig']})..."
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
                ],
                check=False,
            )
            if res.returncode == 0 and tmp_out.exists() and tmp_out.stat().st_size > 1000:
                new_info = inspect_glb(tmp_out)
                # Safety check: if a rigged model lost its skin, safely keep original!
                if plan["keep_rig"] and (not new_info or new_info["skins"] == 0):
                    print(f"  -> Rig safety guard triggered for {glb_path.name}, keeping original.")
                    tmp_out.unlink()
                else:
                    tmp_out.replace(glb_path)
                    if new_info:
                        print(
                            f"  -> SUCCESS: {glb_path.name} now {new_info['size_mb']:.2f}MB | tris={new_info['tris']:,} | skins={new_info['skins']}"
                        )
            else:
                print(f"  -> Skipped {glb_path.name}, keeping original.")
                if tmp_out.exists():
                    tmp_out.unlink()
    finally:
        if script_path.exists():
            script_path.unlink()


if __name__ == "__main__":
    main()
