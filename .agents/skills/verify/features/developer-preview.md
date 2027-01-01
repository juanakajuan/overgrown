# Developer preview and F3 menu

Developer preview lets a developer or verification agent jump straight to any lawn, restoration percentage, upgrade set, buddy count, unlimited battery, or free-camera state via CLI flags or the in-place `F3` menu, without modifying real saves or settings on disk.

## Sub-features

- `preview-standalone` launches with `--preview` in a temporary session with saving disabled, applies live lawn/progress/upgrade/flight/battery edits, and checks that save and settings files remain unchanged.
- `preview-inplace-f3` opens the in-place `F3` menu during a live run, snapshots state on the first edit, pauses saving, and restores the exact pre-F3 position, coins, lawn mask, battery, and persistence on `Restore run`.
- `preview-cli-shot` launches a configured preview from CLI flags, prints the `PREVIEW` state line, waits for rendered frames, saves a 1600x900 PNG, and exits `0` (or `2` on invalid flags).

## How to get to it (user POV)

- Press `F3` while mowing or docked in a debug build to open the in-place `Developer menu`; changes apply immediately, and you can click `Close` or press `F3`/`Esc` to resume (or `Restore run` to undo).
- Launch standalone interactive preview with `godot --audio-driver Dummy --path . -- --preview`.
- Use F3 or Esc to close the menu. In free camera, fly with WASD, change height with Q/E and look around by dragging with the right mouse button.
- Pass these options after the wrapper's `--` separator for a configured preview.

| State | Options |
| --- | --- |
| Lawn and movement | `--lawn=front\|orchard\|pond`, `--progress=0..100`, `--unlimited-battery`, `--free-camera`, `--camera=x,y,z,targetX,targetY,targetZ` |
| Equipment | `--max-upgrades` or `--NAME=N` from zero to the preview cap. `blades` and `battery` 13, `motor` and `mulch` 12, `sharp` 9, `buddies` 2, `buddy_motor` and `buddy_blades` 5, `bramble` and `reed_cutter` 4, `overdrive` 6, `hydro_turbine` 3. |
| Weather | `--weather=auto\|clear\|dew\|rain`, `--golden=auto` or `--golden=0..100` |
| Menus | `--menu` for F3, `--shop` for a funded shop, or `--dock` with `--shop-tab=upgrades\|contracts\|style\|perks` |
| Seasons | `--season=1..10`, `--tokens=0..30`, `--perk_head_start_battery=2`, `--unlock-prestige`, `--prestige-prompt` |
| Contracts | `--contract=0..2`, `--contract-progress=0..100`, `--contract-complete` |
| Style | `--unlock-cosmetics`, `--paint=orchard_red`, `--decal=ID`, `--headlight=ID`, `--topper=ID` from `Cosmetics.CATALOG` |
| Journal | `--journal`, `--journal-tab=treasures\|wildlife\|botanicals\|milestones`, `--journal-discover=partial\|all`, `--journal-claim=ID` |

## Driving it with verify-overgrown.sh

Preconditions:

- `verify-overgrown.sh doctor` exits `0`.
- For `--render` and `preview-shot`, `gamescope` is available.

- **Verify standalone preview and save isolation.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --run-id feat-prev-sa`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-prev-sa/preview-check.log` contains `PASS standalone preview: save isolation, live rebuild, flight, battery, buddies, prestige, docking and reset`.
- **Verify in-place F3 live edits and Restore run.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode inplace --run-id feat-prev-f3`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-prev-f3/preview-check.log` contains `PASS in-place F3: live edits, no restart, save isolation and restore run`.
- **Capture rendered preview frames (`front.png`, `menu.png`, `orchard.png`).** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --render --run-id feat-prev-render`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-prev-render/` contains `front.png`, `menu.png`, `orchard.png` and `pond.png` (each 1600x900).
- **Capture a single configured preview screenshot.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-shot --run-id feat-prev-shot --out front-55.png -- --lawn=front --progress=55 --blades=4`. Exit code is `0`, `preview-shot.log` prints `PREVIEW lawn=front progress=55 ... &"blades": 4 ...`, and `/tmp/overgrown-verify-evidence/feat-prev-shot/front-55.png` exists and is a 1600x900 PNG.
- **Batch captures.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-batch --run-id feat-batch --shots-file /absolute/path/shots.txt`. Each line contains an absolute output PNG path followed by space-separated options, e.g. `/tmp/overgrown-verify-evidence/feat-batch/guide.png --lawn=front --progress=92 --weather=rain --wait=1`. Check each PREVIEW line and inspect each PNG. Use existing directories and paths without spaces.
- **Clean up scratch state.** Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id <id>` for each run ID above and confirm evidence files still exist.

## Gotchas

- Start from gameplay for F3. The title screen, Settings, Journal, power-down and travel block initial entry.
- Default capture waits two frames for the developer menu or three otherwise, then post-draw. Use `--wait=SECONDS` for a positive delay. Batch lines share one process. Use separate runs for isolation.
- `--screenshot=/abs/path.png` requires an absolute path ending in `.png` in an existing directory and is rejected with exit code `2` under Godot's `--headless` driver (`verify-overgrown.sh preview-shot` resolves paths and runs inside `gamescope --backend headless`).
- Bare `--preview` with no other options opens the menu paused; adding any preview option applies it immediately and starts mowing.
- Unspecified CLI options default to `--lawn=front`, `--progress=0`, all upgrades `0`, and both toggles off; `--max-upgrades` can be overridden by explicit level flags in any order.
