---
name: verify
description: "Drive and verify Overgrown (Godot 4.8 3D desktop game) end to end: run real-input headless gameplay checks, isolated save/settings tests, developer preview checks, campaign simulations, and silent Vulkan 1600x900 visual captures via gamescope. Use whenever verifying gameplay, UI, rendering, upgrades, saves, settings, or Orchard travel changes in this repo."
---

# Verify Overgrown

Overgrown is a Godot 4.8 (Forward+) 3D desktop game (`project.godot`, `1600x900` viewport). Its user-facing surfaces are the 3D garden and HUD, keyboard/mouse input (`WASD`/arrows/left-click-hold drive, scroll zoom, `R` dock, `Space` launch, `Esc` settings/pause, `F11` fullscreen, `F3` developer menu), and persistent user data (`overgrown.json` and `settings.cfg` under `$XDG_DATA_HOME/godot/app_userdata/Overgrown/`).

All verification runs through `.agents/skills/verify/scripts/verify-overgrown.sh`, which isolates `XDG_DATA_HOME` per run, tracks started PIDs, and separates disposable scratch state from durable proof artifacts. Read [the feature map](./features/README.md) before driving a feature.

## Launch

Overgrown is a short-lived desktop process rather than a persistent server. "Launch" means preparing the checkout once and then starting each verification drive in its own isolated `XDG_DATA_HOME`.

1. One-time workspace setup (required in fresh clones or linked git worktrees where `.godot/imported` or `assets/models/tree/tree.glb` is missing):
   ```sh
   sh tools/setup.sh
   ```
   In a linked worktree this copies `assets/{hdri,textures,models}` and `.godot/` from the main checkout, runs `python3 tools/fetch_assets.py`, builds `tree.glb` if missing, and runs `godot --headless --path . --import`.
2. Verify readiness with `doctor` (next section). Ready means `godot` 4.8+, `project.godot`, `.godot/imported`, and `assets/models/tree/tree.glb` are all present (and `gamescope` is present when visual frames are needed).
3. Interactive desktop launch (only when a human wants to play manually; never touches the user's real save when `--fresh` is passed):
   ```sh
   godot --path . -- --fresh
   ```
4. Parallelism and isolation: every `verify-overgrown.sh` invocation creates `/tmp/overgrown-verify-scratch/<run-id>/xdg_data` and exports `XDG_DATA_HOME` to it, so concurrent runs never share saves or touch `~/.local/share/godot/app_userdata/Overgrown/`. Run `gamescope` visual captures sequentially if you are comparing GPU frame timings.

## Doctor

Run this read-only check first before any drive or whenever a run behaves unexpectedly:

```sh
.agents/skills/verify/scripts/verify-overgrown.sh doctor
```

Expected output includes `repo_root`, `git_head`, `git_branch`, `godot` (4.8+), `project_godot=ok`, `import_cache=ok`, `tree_model=ok`, and `gamescope=...`. Exit code `0` means the checkout is ready to drive; non-zero names the exact missing prerequisite.

## Drive

Use `.agents/skills/verify/scripts/verify-overgrown.sh` with an explicit `--run-id` so cleanup targets only that run:

- **Full real-input gameplay, UI, save, settings, and Orchard check (headless):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh check --run-id verify-core
  ```
  Runs `tools/check.gd` via `godot --headless --audio-driver Dummy --path . --fixed-fps 60 -- --check` inside an isolated `XDG_DATA_HOME`. Exercises intro, WASD and mouse driving, cutting, coins, treasures, docking (`R`), shop card clicks, buddy spawning/modes/upgrades, brush routes, 95%+ patch beacons/HUD pointer, 100% completion, Esc settings modal & persistence, legacy 97% save, Orchard travel, fallen apples, and return.
- **Developer preview & F3 menu check (headless or rendered):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --run-id verify-prev
  .agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode inplace --run-id verify-f3
  ```
  Add `--render` to capture `front.png`, `menu.png`, and `orchard.png` (1600x900) through `gamescope --backend headless`.
- **Silent rendered screenshot of any game state (1600x900 Vulkan Forward+):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh preview-shot \
    --run-id verify-shot \
    --out front-55.png \
    -- --lawn=front --progress=55 --blades=4
  ```
  Supported preview flags after `--`: `--lawn=front|orchard`, `--progress=0..100`, `--max-upgrades`, `--free-camera`, `--unlimited-battery`, `--blades=0..8`, `--battery=0..8`, `--motor=0..7`, `--sharp=0..4`, `--mulch=0..8`, `--buddies=0..2`, `--buddy_motor=0..2`, `--buddy_blades=0..2`. Exits `2` on invalid flags and `1` on capture failure.
- **Unattended real-play demo with intro, trip, and shop screenshots:**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh demo --render --run-id verify-demo -- --trips=1 --shots=2
  ```
  Omit `--render` for a fast headless pacing log. Optional flags after `--`: `--trips=N`, `--shots=N`, `--grant=N`, `--fast=N`, `--premow`.
- **Full two-lawn campaign simulation (headless balance & completion):**
  ```sh
  .agents/skills/verify/scripts/verify-overgrown.sh campaign --strategy cheap --seed 1 --run-id verify-camp
  ```
  Valid strategies: `cheap`, `solo`, `crew`.

## Evidence

Proof artifacts are written to `/tmp/overgrown-verify-evidence/<run-id>/` (or the directory passed to `--evidence-dir`). Each run writes:
- `meta.txt`: `run_id`, `subcommand`, `exit_code`, `log`, `evidence_dir`, `scratch_dir`.
- `<subcommand>.log`: complete stdout/stderr including every `PASS`/`FAIL`, `PREVIEW`, `SHOT`, `TRIP`, or `RESULT` line.
- `*.png`: real 1600x900 Vulkan Forward+ screenshots when running `preview-shot`, `preview-check --render`, or `demo --render`.

Proof standards:
- Drive the real user path (real `InputEventKey` / `InputEventMouseButton` events, real UI buttons, real CLI flags) rather than calling internal setters as a substitute.
- Capture both the action and the resulting observable state (e.g., `PASS` assertions plus rendered PNGs for visual/UI changes).
- Verify side effects alongside visible output: reload saves/settings from disk in isolated `XDG_DATA_HOME`, and check SHA-256 digests when proving `--preview` / F3 save isolation.
- Note on dry/isolated modes: `--fresh`, `--demo`, `--campaign`, and `--preview` disable `Game.persist` (and `--preview` disables `Settings.persist`), while `--check` writes `user://check.json` and `user://check_settings.cfg` inside the isolated `XDG_DATA_HOME` and deletes them at the end of the run.
- Godot's `--headless` driver skips rendering; never claim visual proof from a `--headless` run. Use `preview-shot`, `demo --render`, or `preview-check --render` (backed by `gamescope --backend headless`) and inspect the saved PNG.

## Cleanup

After every run (including failed runs), clean up scratch state and any leftover tracked PIDs:

```sh
.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id <run-id>
```

Cleanup kills only PIDs recorded in `/tmp/overgrown-verify-scratch/<run-id>/pids` (never `pkill godot` or `killall gamescope`) and removes `/tmp/overgrown-verify-scratch/<run-id>`. It **never** deletes `/tmp/overgrown-verify-evidence/<run-id>/` — confirm the proof files still exist after cleanup.

## Helpers

- [verify-overgrown.sh](./scripts/verify-overgrown.sh): executable wrapper for `doctor`, `check`, `preview-check`, `preview-shot`, `demo`, `campaign`, and `cleanup`. Run without arguments to print usage.
- [features/README.md](./features/README.md): index of mapped user-facing features and per-feature verification recipes.
