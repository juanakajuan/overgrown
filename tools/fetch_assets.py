#!/usr/bin/env python3
"""Download CC0 Poly Haven assets for the overgrown game.

Stdlib only. Idempotent: existing files with a matching md5 are skipped.
"""

from __future__ import annotations

import difflib
import hashlib
import json
import os
import sys
import tempfile
import threading
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
API = "https://api.polyhaven.com"
USER_AGENT = "asset-fetch/1.0"
WORKERS = 8

MODELS_2K = [
    "jacaranda_tree", "shrub_02", "dandelion_01",
    "periwinkle_plant", "flower_ursinia",
    "flower_empodium", "tree_stump_01", "rock_moss_set_01",
]
MODELS_1K = [
    "garden_gnome", "boombox", "rubber_duck_toy", "treasure_chest",
    "concrete_cat_statue", "wooden_picnic_table",
    "watering_can_metal_01", "dirty_football", "wooden_bucket_02",
    "street_lamp_01", "planter_box_01", "wine_barrel_01", "wooden_lantern_01",
    "food_apple_01", "dry_branches_medium_01", "rock_moss_set_02",
    "fern_02", "grass_medium_02", "flower_gazania", "celandine_01",
    "wine_bottles_01", "wooden_crate_01", "planter_pot_clay",
    "potted_plant_01", "potted_plant_02", "potted_plant_04", "wicker_basket_01", "brass_goblets",
    "painted_wooden_bench", "shrub_03", "shrub_04", "antique_ceramic_vase_01",
    "marble_bust_01", "horse_statue_01", "brass_vase_03",
    "flower_heliophila", "brass_diya_lantern",
]
TEXTURES_2K = [
    "leafy_grass", "weathered_planks",
    "cobblestone_floor_08",
    "rustic_stone_wall_02", "sandstone_blocks_05",
    "oak_wood_planks", "terracotta_floor_tiles",
    "marble_01", "white_sandstone_blocks_02", "roof_slates_02", "farm_soil",
    "metal_plate_02",
]
HDRIS_2K = [ "belfast_sunset_puresky",
]

# Free CC BY 4.0 .glb models for wildlife and pond plants not in Poly Haven.
EXTRA_MODELS = [
    ("american_bullfrog", "https://vinish-models.pages.dev/frogs-and-toads/american-bullfrog.glb",
     "Vinish.dev", "https://vinish.dev/free-3d-models/frogs-and-toads", "CC BY 4.0"),
    ("songbird", "https://polyfork.dev/cdn/songbird-base.glb",
     "Polyfork", "https://polyfork.dev/asset/songbird-base", "CC BY 4.0"),
    ("lily_pad", "https://polyfork.dev/cdn/lily-pad-86edbb.glb",
     "Polyfork", "https://polyfork.dev/asset/lily-pad-86edbb", "CC BY 4.0"),
    ("lotus_cluster", "https://polyfork.dev/cdn/lotus-flower-cluster-bc129a.glb",
     "Polyfork", "https://polyfork.dev/asset/lotus-flower-cluster-bc129a", "CC BY 4.0"),
    ("cattail_reed", "https://polyfork.dev/cdn/cattail-reed-6abbb3.glb",
     "Polyfork", "https://polyfork.dev/asset/cattail-reed-6abbb3", "CC BY 4.0"),
    ("butterfly", "https://polyfork.dev/cdn/butterfly-base.glb",
     "Polyfork", "https://polyfork.dev/asset/butterfly-base", "CC BY 4.0"),
    ("dragonfly", "https://polyfork.dev/cdn/meganeura-giant-dragonfly-bd3c5d.glb",
     "Polyfork", "https://polyfork.dev/asset/meganeura-giant-dragonfly-bd3c5d", "CC BY 4.0"),
]

lock = threading.Lock()
failures: list[str] = []
substitutions: list[str] = []
files_written: list[str] = []
files_skipped = 0


def note_failure(msg: str) -> None:
    with lock:
        failures.append(msg)
    print(f"FAILURE: {msg}", flush=True)


def md5_file(path: Path) -> str:
    h = hashlib.md5()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def http_get(url: str, retries: int = 3) -> bytes:
    last: Exception | None = None
    for attempt in range(retries):
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                return resp.read()
        except urllib.error.HTTPError as e:
            last = e
            if 400 <= e.code < 500:
                raise
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last = e
        if attempt + 1 < retries:
            import time
            time.sleep(1.5 * (attempt + 1))
    assert last is not None
    raise last


def api_json(path: str):
    data = http_get(API + path)
    return json.loads(data.decode("utf-8"))


def download(task: tuple[str, Path, str]) -> None:
    global files_skipped
    url, dest, expected_md5 = task
    rel = str(dest.relative_to(ROOT))
    if dest.is_file() and (not expected_md5 or md5_file(dest) == expected_md5):
        with lock:
            files_skipped += 1
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(dir=dest.parent, prefix=dest.name + ".", suffix=".part")
    tmp = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as f:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            last: Exception | None = None
            for attempt in range(3):
                try:
                    with urllib.request.urlopen(req, timeout=300) as resp:
                        f.seek(0)
                        f.truncate()
                        while True:
                            chunk = resp.read(1 << 20)
                            if not chunk:
                                break
                            f.write(chunk)
                    last = None
                    break
                except urllib.error.HTTPError as e:
                    last = e
                    if 400 <= e.code < 500:
                        break
                except (urllib.error.URLError, TimeoutError, OSError) as e:
                    last = e
                if attempt < 2:
                    import time
                    time.sleep(1.5 * (attempt + 1))
            if last is not None:
                raise last
        if expected_md5:
            actual = md5_file(tmp)
            if actual != expected_md5:
                raise ValueError(f"md5 mismatch (got {actual}, expected {expected_md5})")
        os.replace(tmp, dest)
        with lock:
            files_written.append(rel)
        print(f"GET  {rel}", flush=True)
    except Exception as e:
        tmp.unlink(missing_ok=True)
        note_failure(f"{rel}: {type(e).__name__}: {e}")


def safe_relative(rel: str) -> PurePosixPath | None:
    if not rel or "\\" in rel or "\x00" in rel:
        return None
    p = PurePosixPath(rel)
    if p.is_absolute() or ".." in p.parts:
        return None
    if any(part in ("", ".") for part in p.parts):
        return None
    return p


def fetch_files_json(asset_id: str):
    try:
        return api_json(f"/files/{asset_id}")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        note_failure(f"api /files/{asset_id}: HTTP {e.code}")
        return "ERROR"
    except Exception as e:
        note_failure(f"api /files/{asset_id}: {type(e).__name__}: {e}")
        return "ERROR"


def plan_model(asset_id: str, res: str, tasks: list, credits: list) -> None:
    data = fetch_files_json(asset_id)
    if data is None:
        note_failure(f"model {asset_id}: /files returned 404")
        return
    if data == "ERROR":
        return
    try:
        gltf = data["gltf"][res]["gltf"]
    except (KeyError, TypeError):
        note_failure(f"model {asset_id}: missing gltf/{res}/gltf in API response")
        return
    model_dir = ASSETS / "models" / asset_id
    dest = model_dir / f"{asset_id}.gltf"
    if gltf.get("url"):
        tasks.append((gltf["url"], dest, gltf.get("md5", "")))
    else:
        note_failure(f"model {asset_id}: gltf entry has no url")
    include = gltf.get("include") or {}
    for rel, entry in include.items():
        rp = safe_relative(rel)
        if rp is None:
            note_failure(f"model {asset_id}: rejected include path {rel!r}")
            continue
        if not isinstance(entry, dict) or not entry.get("url"):
            note_failure(f"model {asset_id}: include {rel!r} has no url")
            continue
        tasks.append((entry["url"], model_dir.joinpath(*rp.parts), entry.get("md5", "")))
    credits.append(asset_id)


def plan_texture(asset_id: str, res: str, tasks: list, credits: list) -> None:
    data = fetch_files_json(asset_id)
    if data is None:
        # Fall back to closest existing texture id from the asset list.
        try:
            all_textures = api_json("/assets?t=textures")
            ids = sorted(all_textures.keys())
            match = difflib.get_close_matches(asset_id, ids, n=1, cutoff=0.0)[0]
        except Exception as e:
            note_failure(f"texture {asset_id}: 404 and asset list failed: {type(e).__name__}: {e}")
            return
        substitutions.append(f"{asset_id} -> {match} (404)")
        print(f"SUBSTITUTION: {asset_id} 404, using {match}", flush=True)
        asset_id = match
        data = fetch_files_json(asset_id)
        if data is None:
            note_failure(f"texture {asset_id}: /files returned 404 (substitute)")
            return
        if data == "ERROR":
            return
    out_dir = ASSETS / "textures" / asset_id
    wanted = [("Diffuse", "diff"), ("nor_gl", "nor"), ("arm", "arm")]
    for api_map, suffix in wanted:
        entry = None
        try:
            entry = data[api_map][res]["jpg"]
        except (KeyError, TypeError):
            if api_map == "arm":
                print(f"WARNING: texture {asset_id}: no arm map; checking AO/Rough", flush=True)
                has_ao = "AO" in data and res in data.get("AO", {})
                has_rough = "Rough" in data and res in data.get("Rough", {})
                if has_ao and has_rough:
                    try:
                        ao = data["AO"][res]["jpg"]
                        rough = data["Rough"][res]["jpg"]
                        if ao.get("url"):
                            tasks.append((ao["url"], out_dir / f"{asset_id}_ao.jpg", ao.get("md5", "")))
                        if rough.get("url"):
                            tasks.append((rough["url"], out_dir / f"{asset_id}_rough.jpg", rough.get("md5", "")))
                    except (KeyError, TypeError):
                        note_failure(f"texture {asset_id}: AO/Rough present but jpg/{res} missing")
                else:
                    note_failure(f"texture {asset_id}: missing arm map (no AO/Rough fallback at {res})")
            else:
                note_failure(f"texture {asset_id}: missing {api_map}/{res}/jpg")
            continue
        if not isinstance(entry, dict) or not entry.get("url"):
            note_failure(f"texture {asset_id}: {api_map}/{res}/jpg has no url")
            continue
        tasks.append((entry["url"], out_dir / f"{asset_id}_{suffix}.jpg", entry.get("md5", "")))
    credits.append(asset_id)


def plan_hdri(asset_id: str, res: str, tasks: list, credits: list) -> None:
    data = fetch_files_json(asset_id)
    if data is None:
        note_failure(f"hdri {asset_id}: /files returned 404")
        return
    if data == "ERROR":
        return
    try:
        entry = data["hdri"][res]["hdr"]
        url = entry["url"]
        md5 = entry.get("md5", "")
    except (KeyError, TypeError):
        note_failure(f"hdri {asset_id}: missing hdri/{res}/hdr in API response")
        return
    tasks.append((url, ASSETS / "hdri" / f"{asset_id}.hdr", md5))
    credits.append(asset_id)


def write_credits(credits: list[str]) -> None:
    authors: dict[str, str] = {}
    ids = list(dict.fromkeys(credits))
    for asset_id in ids:
        try:
            info = api_json(f"/info/{asset_id}")
            names = list((info.get("authors") or {}).keys())
            authors[asset_id] = ", ".join(names) if names else "Unknown"
        except Exception as e:
            note_failure(f"info {asset_id}: {type(e).__name__}: {e}")
            authors[asset_id] = "Unknown"
    lines = [
        "# Asset Credits",
        "",
        "Environment models, textures, and sky are from [Poly Haven](https://polyhaven.com) under CC0.",
        "Wildlife and pond plant models are from [Vinish.dev](https://vinish.dev/free-3d-models) and [Polyfork](https://polyfork.dev) under CC BY 4.0.",
        "",
        "| Asset ID | Authors | Source | License |",
        "| --- | --- | --- | --- |",
    ]
    for asset_id in ids:
        lines.append(
            f"| {asset_id} | {authors[asset_id]} | https://polyhaven.com/a/{asset_id} | CC0 |"
        )
    for asset_id, _url, author, source, lic in EXTRA_MODELS:
        lines.append(f"| {asset_id} | {author} | {source} | {lic} |")
    lines.append("")
    ASSETS.mkdir(parents=True, exist_ok=True)
    (ASSETS / "CREDITS.md").write_text("\n".join(lines), encoding="utf-8")
    print(f"WROTE assets/CREDITS.md ({len(ids) + len(EXTRA_MODELS)} assets)", flush=True)


def dir_size(path: Path) -> int:
    total = 0
    for p in path.rglob("*"):
        if p.is_file():
            total += p.stat().st_size
    return total


def main() -> int:
    tasks: list[tuple[str, Path, str]] = []
    credits: list[str] = []

    for asset_id in MODELS_2K:
        plan_model(asset_id, "2k", tasks, credits)
    for asset_id in MODELS_1K:
        plan_model(asset_id, "1k", tasks, credits)
    for asset_id in TEXTURES_2K:
        plan_texture(asset_id, "2k", tasks, credits)
    for asset_id in HDRIS_2K:
        plan_hdri(asset_id, "2k", tasks, credits)
    for asset_id, url, _author, _source, _lic in EXTRA_MODELS:
        tasks.append((url, ASSETS / "models" / asset_id / f"{asset_id}.glb", ""))

    # Deduplicate by destination path, keeping the first task.
    seen: set[Path] = set()
    unique_tasks = []
    for t in tasks:
        if t[1] in seen:
            note_failure(f"duplicate destination skipped: {t[1].relative_to(ROOT)}")
            continue
        seen.add(t[1])
        unique_tasks.append(t)

    print(f"Planned {len(unique_tasks)} files across {len(set(credits))} assets", flush=True)
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        futures = [pool.submit(download, t) for t in unique_tasks]
        for fut in as_completed(futures):
            try:
                fut.result()
            except Exception as e:
                note_failure(f"worker: {type(e).__name__}: {e}")

    write_credits(credits)

    total = dir_size(ASSETS)
    print("", flush=True)
    print(f"Files written: {len(files_written)}", flush=True)
    print(f"Files skipped (md5 match): {files_skipped}", flush=True)
    for s in substitutions:
        print(f"Substitution: {s}", flush=True)
    if failures:
        print(f"Failures ({len(failures)}):", flush=True)
        for f in failures:
            print(f"  - {f}", flush=True)
    else:
        print("Failures: none", flush=True)
    print(f"Total size on disk (assets/): {total} bytes ({total / (1024 * 1024):.1f} MiB)", flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
