---
name: verify
description: "Drive and verify Overgrown (Godot 4.8 3D desktop game) end to end: run real-input headless gameplay checks, isolated save/settings tests, developer preview checks, campaign simulations, and silent Vulkan 1600x900 visual captures via gamescope. Use whenever verifying gameplay, UI, rendering, upgrades, saves, settings, save slots, journal, seasons, or lawn travel changes in this repo."
---

# Verify Overgrown

Overgrown is a Godot 4.8 (Forward+) 3D desktop game (`project.godot`, `1600x900` viewport). Its user-facing surfaces are the 3D garden and HUD, keyboard/mouse input (`WASD`/arrows/left-click-hold drive, scroll zoom, `R` dock, `Space`/`Enter` launch, `J` journal, `Esc` settings/pause, `F11` fullscreen, `F3` developer menu), and persistent user data (`overgrown_slot_1.json` through `overgrown_slot_3.json` and `settings.cfg` under `$XDG_DATA_HOME/godot/app_userdata/Overgrown/`).

All verification runs through `.agents/skills/verify/scripts/verify-overgrown.sh`, which isolates `XDG_DATA_HOME` per run, tracks started PIDs, and separates disposable scratch state from durable proof artifacts. Read [the feature map](./features/README.md) before driving a feature.

## Launch

Overgrown is a short-lived desktop process rather than a persistent server. "Launch" means preparing the checkout once and then starting each verification drive in its own isolated `XDG_DATA_HOME`.

1. One-time workspace setup (required in fresh clones or linked git worktrees where `.godot/imported` or `assets/models/tree/tree.glb` is missing):
   ```sh
   sh tools/setup.sh
   ```
   In a linked worktree this copies `assets/{hdri,textures,models}` and `.godot/` from the main checkout when available. It skips asset setup when seeded and reimports stale script classes. Use `sh tools/setup.sh --force` to recheck assets and import.
2. Verify readiness with `doctor` (next section). Ready means `godot` 4.8+, `project.godot`, `.godot/imported`, and `assets/models/tree/tree.glb` are all present (and `gamescope` is present when visual frames are needed).
3. Each `verify-overgrown.sh` drive creates `/tmp/overgrown-verify-scratch/<run-id>/xdg_data` and exports `XDG_DATA_HOME` to it, so concurrent runs never share saves or touch `~/.local/share/godot/app_userdata/Overgrown/`. Run `gamescope` visual captures sequentially if you are comparing GPU frame timings.

## Doctor

Run this read-only check first before any drive or whenever a run behaves unexpectedly:

```sh
.agents/skills/verify/scripts/verify-overgrown.sh doctor
```

Expected output includes `repo_root`, `git_head`, `git_branch`, `godot` (4.8+), `project_godot=ok`, `import_cache=ok`, `tree_model=ok`, and `gamescope=...`. Check the printed version and gamescope path yourself. Exit status checks for Godot, project, import directory and tree model only.

## Drive

Use `.agents/skills/verify/scripts/verify-overgrown.sh` with an explicit `--run-id` so cleanup targets only that run:

- **Gameplay, UI, saves and progression (headless):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh check --run-id verify-core
  ```
  Runs `tools/check.gd` via `godot --headless --audio-driver Dummy --path . --fixed-fps 60 -- --check` inside an isolated `XDG_DATA_HOME`. Combines input events with seeded state and direct calls. Covers title and slots, intro, WASD and mouse driving, cutting, coins, treasures, docking (`R`), shop card clicks, buddy spawning/modes/upgrades, brush routes, 90%+ patch beacons/HUD pointer, 100% completion, Esc settings modal & persistence, legacy 97% save, all three lawns, weather, sound triggers, seasons, cosmetics, journal and contracts.
- **Title screen and save slots (rendered, gamescope required):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh title-shots --run-id verify-title
  ```
  Inspect `title_screen.png`, `save_slots.png`, `delete_confirm.png` and `settings_return_to_title.png`. Always use the wrapper because the fixture overwrites slots 1 and 2 and deletes slot 3.
- **Developer preview & F3 menu check (headless or rendered):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --run-id verify-prev
  .agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode inplace --run-id verify-f3
  ```
  Add `--render` to standalone mode to capture `front.png`, `menu.png`, `orchard.png` and `pond.png` (1600x900) through `gamescope --backend headless`.
- **Silent rendered screenshot of any game state (1600x900 Vulkan Forward+):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh preview-shot \
    --run-id verify-shot \
    --out front-55.png \
    -- --lawn=front --progress=55 --blades=4
  ```
  See [preview options and batch captures](./features/developer-preview.md). Check the log and PNG as well as the wrapper status.
- **Unattended real-play demo with intro, trip, and shop screenshots:**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh demo --render --run-id verify-demo -- --trips=1 --shots=2
  ```
  Omit `--render` for a fast headless pacing log. Optional flags after `--`: `--trips=N`, `--shots=N`, `--grant=N`, `--fast=N`, `--premow`.
- **Full three-lawn campaign simulation (headless balance & completion):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh campaign --strategy cheap --seed 1 --run-id verify-camp
  ```
  Expect a `RESULT` for front, orchard and pond. For multiple runs use `campaign-matrix --strategies "cheap solo crew" --seeds "1 2" --hz 60 --jobs 2 --run-id verify-matrix`. Each cell has separate data and a log. The combined log contains only results.

## Evidence

Proof artifacts are written to `/tmp/overgrown-verify-evidence/<run-id>/` (or the directory passed to `--evidence-dir`). Each run writes:
- `meta.txt`: `run_id`, `subcommand`, `exit_code`, `log`, `evidence_dir`, `scratch_dir`.
- `<subcommand>.log`: for campaign-matrix, combined results with full per-cell logs alongside. Otherwise, complete stdout/stderr including every `PASS`/`FAIL`, `PREVIEW`, `SHOT`, `TRIP`, or `RESULT` line.
- `*.png`: real 1600x900 Vulkan Forward+ screenshots when running `title-shots`, `preview-shot`, standalone `preview-check --render`, or `demo --render`.

Proof standards:
- Drive the real user path (real `InputEventKey` / `InputEventMouseButton` events, real UI buttons, real CLI flags) rather than calling internal setters as a substitute.
- Capture both the action and the resulting observable state (e.g., `PASS` assertions plus rendered PNGs for visual/UI changes).
- Verify side effects alongside visible output: reload saves/settings from disk in isolated `XDG_DATA_HOME`, and compare file digests for preview isolation. A fresh preview check compares missing files before and after. It does not test existing slot files.
- Note on dry/isolated modes: `--fresh`, `--demo`, `--campaign`, and `--preview` disable `Game.persist` (and `--preview` disables `Settings.persist`), while `--check` writes `user://check.json`, `user://check_settings.cfg` and fixtures in `user://check_slots/` inside the isolated data directory.
- Godot's `--headless` driver skips rendering; never claim visual proof from a `--headless` run. Use `preview-shot`, `demo --render`, or `preview-check --render` (backed by `gamescope --backend headless`) and inspect the saved PNG.

## Cleanup

After every run (including failed runs), clean up scratch state and any leftover tracked PIDs:

```sh
.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id <run-id>
```

Cleanup kills only PIDs recorded in `/tmp/overgrown-verify-scratch/<run-id>/pids` (never `pkill godot` or `killall gamescope`) and removes `/tmp/overgrown-verify-scratch/<run-id>`. It **never** deletes `/tmp/overgrown-verify-evidence/<run-id>/` — confirm the proof files still exist after cleanup.

## Helpers

- [verify-overgrown.sh](./scripts/verify-overgrown.sh): executable wrapper for `doctor`, `check`, `title-shots`, `preview-check`, `preview-shot`, `preview-batch`, `demo`, `campaign`, `campaign-matrix`, and `cleanup`. Run without arguments to print usage.
- [features/README.md](./features/README.md): index of mapped user-facing features and per-feature verification recipes.
