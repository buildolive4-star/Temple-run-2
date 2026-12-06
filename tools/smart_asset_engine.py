#!/usr/bin/env python3
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG_PATH = ROOT / "smart_asset_config.json"
SOURCE_DIRS = [ROOT / "incoming" / "models", ROOT / "Asset", ROOT]
ORIGINALS_MODELS = ROOT / "originals" / "models"
PROCESSED_MODELS = ROOT / "processed" / "models"
LOD_DIR = ROOT / "generated" / "lod"
COLLISION_DIR = ROOT / "generated" / "collisions"
REPORTS_DIR = ROOT / "reports"
MODEL_EXTS = {".glb", ".gltf", ".fbx", ".obj"}


def load_config() -> dict:
    if CONFIG_PATH.exists():
        return json.loads(CONFIG_PATH.read_text())
    return {
        "core_rules": {
            "preserve_original_models": True,
            "allow_quality_override_above_100k": True,
            "quality_override_max_triangles": 150000,
        },
        "category_triangle_budgets": {
            "tree": 100000,
            "character": 100000,
            "building": 100000,
            "vehicle": 80000,
            "rock_prop": 40000,
        },
    }


def pick_budget(name: str, cfg: dict) -> int:
    low = name.lower()
    budgets = cfg.get("category_triangle_budgets", {})
    if low.startswith("tree_") or "tree" in low:
        return int(budgets.get("tree", 100000))
    if low.startswith("bldg_") or "gate" in low or "tripo demo" in low or "arch" in low:
        return int(budgets.get("building", 100000))
    if low.startswith("veh_"):
        return int(budgets.get("vehicle", 80000))
    if low.startswith("prop_") or low.startswith("rock_"):
        return int(budgets.get("rock_prop", 40000))
    return int(budgets.get("character", 100000))


def clean_stem(name: str) -> str:
    stem = Path(name).stem.lower().replace(" ", "_")
    if "male" in stem and ("modell" in stem or "explorer" in stem):
        return "male_explorer"
    if "tripo_demo" in stem or "gate" in stem:
        return "tripo_demo_model"
    if "tree" in stem:
        return "ancient_tree"
    return stem


def process_model(model_path: Path, cfg: dict) -> None:
    stem = clean_stem(model_path.name)
    target_tris = pick_budget(model_path.name, cfg)
    core = cfg.get("core_rules", {})
    override_cap = int(core.get("quality_override_max_triangles", 150000))
    allow_override = bool(core.get("allow_quality_override_above_100k", True))

    ORIGINALS_MODELS.mkdir(parents=True, exist_ok=True)
    backup = ORIGINALS_MODELS / model_path.name
    if not backup.exists():
        shutil.copy2(model_path, backup)

    PROCESSED_MODELS.mkdir(parents=True, exist_ok=True)
    LOD_DIR.mkdir(parents=True, exist_ok=True)
    COLLISION_DIR.mkdir(parents=True, exist_ok=True)
    REPORTS_DIR.mkdir(parents=True, exist_ok=True)

    out_lod0 = PROCESSED_MODELS / f"{stem}.glb"
    report_file = REPORTS_DIR / f"{stem}_report.json"

    cmd = [
        "blender",
        "--background",
        "--python",
        str(ROOT / "tools" / "blender_optimize.py"),
        "--",
        str(model_path),
        str(out_lod0),
        str(LOD_DIR),
        str(COLLISION_DIR),
        str(target_tris),
        str(override_cap),
        "1" if allow_override else "0",
        str(report_file),
    ]
    subprocess.run(cmd, check=True)

    if out_lod0.exists():
        subprocess.run(
            [
                "npx",
                "--yes",
                "@gltf-transform/cli",
                "optimize",
                str(out_lod0),
                str(out_lod0),
                "--compress",
                "meshopt",
            ],
            check=False,
        )


def main() -> None:
    cfg = load_config()
    for src_dir in SOURCE_DIRS:
        if not src_dir.exists():
            continue
        for item in sorted(src_dir.iterdir()):
            if item.is_file() and item.suffix.lower() in MODEL_EXTS:
                print(f"[SmartAssetEngine] Optimizing {item}...")
                process_model(item, cfg)


if __name__ == "__main__":
    main()
