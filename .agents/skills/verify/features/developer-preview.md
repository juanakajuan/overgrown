# Developer preview and F3 menu

Developer preview lets a developer or verification agent jump straight to any lawn, restoration percentage, upgrade set, buddy count, unlimited battery, or free-camera state via CLI flags or the in-place `F3` menu, without modifying real saves or settings on disk.

## Sub-features

- `preview-standalone` launches with `--preview` in a temporary session with saving disabled, applies live lawn/progress/upgrade/flight/battery edits, and verifies SHA-256 save/settings isolation.
- `preview-inplace-f3` opens the in-place `F3` menu during a live run, snapshots state on the first edit, pauses saving, and restores the exact pre-F3 position, coins, lawn mask, battery, and persistence on `Restore run`.
- `preview-cli-shot` launches a configured preview from CLI flags, prints the `PREVIEW` state line, renders 4.5 seconds of play, saves a 1600x900 PNG, and exits `0` (or `2` on invalid flags).

## How to get to it (user POV)

- Press `F3` from the title screen, mowing, or dock in a debug build to open the in-place `Developer menu`; adjust controls and click `Apply` (or `Restore run` to undo).
- Launch standalone interactive preview with `godot --audio-driver Dummy --path . -- --preview`.
- Launch a configured preview or screenshot directly via CLI flags (`--lawn`, `--progress`, `--max-upgrades`, `--free-camera`, `--unlimited-battery`, `--blades`, `--battery`, `--motor`, `--sharp`, `--mulch`, `--buddies`, `--buddy_motor`, `--buddy_blades`, `--screenshot`).

## Driving it with verify-overgrown.sh

Preconditions:

- `verify-overgrown.sh doctor` exits `0`.
- For `--render` and `preview-shot`, `gamescope` is available.

- **Verify standalone preview and save isolation.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --run-id feat-prev-sa`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-prev-sa/preview-check.log` contains `PASS standalone preview: save isolation, live rebuild, flight, battery, buddies, docking and reset`.
- **Verify in-place F3 live edits and Restore run.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode inplace --run-id feat-prev-f3`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-prev-f3/preview-check.log` contains `PASS in-place F3: live edits, no restart, save isolation and restore run`.
- **Capture rendered preview frames (`front.png`, `menu.png`, `orchard.png`).** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --render --run-id feat-prev-render`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-prev-render/` contains `front.png`, `menu.png`, and `orchard.png` (each 1600x900).
- **Capture a single configured preview screenshot.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-shot --run-id feat-prev-shot --out front-55.png -- --lawn=front --progress=55 --blades=4`. Exit code is `0`, `preview-shot.log` prints `PREVIEW lawn=front progress=55 ... &"blades": 4 ...`, and `/tmp/overgrown-verify-evidence/feat-prev-shot/front-55.png` exists and is a 1600x900 PNG.
- **Clean up scratch state.** Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id <id>` for each run ID above and confirm evidence files still exist.

## Gotchas

- `--screenshot=/abs/path.png` requires an absolute path ending in `.png` in an existing directory and is rejected with exit code `2` under Godot's `--headless` driver (`verify-overgrown.sh preview-shot` resolves paths and runs inside `gamescope --backend headless`).
- Bare `--preview` with no other options opens the menu paused; adding any preview option applies it immediately and starts mowing.
- Unspecified CLI options default to `--lawn=front`, `--progress=0`, all upgrades `0`, and both toggles off; `--max-upgrades` can be overridden by explicit level flags in any order.
