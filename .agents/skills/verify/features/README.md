# Overgrown verification map

This directory is the maintained source for verifying the user-facing behavior of Overgrown. Read this index before driving the app, then follow the matching feature file.

## Baseline preconditions

- Run `.agents/skills/verify/scripts/verify-overgrown.sh doctor` and confirm `godot` 4.8+, `project_godot=ok`, `import_cache=ok`, and `tree_model=ok`.
- If `.godot/imported` or `assets/models/tree/tree.glb` is missing (common in a fresh git worktree), run `sh tools/setup.sh` first.
- Every run uses a unique `--run-id <id>` so `verify-overgrown.sh` isolates `XDG_DATA_HOME` under `/tmp/overgrown-verify-scratch/<id>/xdg_data`.
- For visual screenshot proofs, `gamescope` must be reported as available by `doctor`.
- Never run verification against the user's real `~/.local/share/godot/app_userdata/Overgrown/` save folder.

## Driving conventions

- Start every recipe from a clean isolated `XDG_DATA_HOME` unless the recipe explicitly seeds a save inside that scratch dir.
- Treat every `verify-overgrown.sh` command as literal; keep flags and `--` separators intact.
- Use headless modes (`check`, `preview-check`, `campaign`) for deterministic logic, input, and persistence assertions.
- Use rendered modes (`title-shots`, `preview-batch`, `preview-shot`, `preview-check --render`, `demo --render`) when verifying 3D visuals, HUD layout, shaders, or mower/garden appearance.
- Always run `verify-overgrown.sh cleanup --run-id <id>` after each run (pass or fail) and confirm proof files remain in `/tmp/overgrown-verify-evidence/<id>/`.

## Proof and skip reporting

- Capture both the action and the resulting observable state, not only a final screen.
- Logic proof includes the command, exit code (`0`), and matching `PASS` or `RESULT` lines from `<subcommand>.log`.
- Visual proof includes a 1600x900 PNG rendered via `gamescope --backend headless` (never `--headless` Godot alone) inspected for the expected scene/HUD state.
- Persistence proof includes reloading from disk in the same isolated `XDG_DATA_HOME` (or comparing SHA-256 digests when proving non-persistence).
- Record the feature ID and entry point used with every artifact.
- If a precondition is missing (for example, `gamescope` unavailable), report the failure and the unmet precondition rather than weakening the journey.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible behavior. It then uses exactly four H2 sections in this order:

1. `Sub-features` lists short IDs with one line for each behavior.
2. `How to get to it (user POV)` lists every user entry point.
3. `Driving it with verify-overgrown.sh` starts with `Preconditions:` and pairs each user action with an exact command and observable result.
4. `Gotchas` lists traps that can waste or invalidate a verification run.

## Features

- [Title and save slots](./title-and-slots.md) covers Play, Continue, slot management, legacy migration and returning to the title.
- [Garden Journal](./garden-journal.md) covers discovery, reward claims and seasonal carryover.
- [Core mowing loop](./mowing-loop.md) covers waking up, WASD/mouse driving, grass cutting, coins, flow, treasures, brush routes, weather, flow cues, 90% patch guides, and 100% lawn completion.
- [Dock shop and Little Friends](./dock-shop-and-buddies.md) covers contracts, customization, seasonal perks, returning to the dock, buying upgrades, spawning and directing buddies, shared buddy upgrades, and save reload.
- [Orchard and lawn travel](./orchard-and-travel.md) covers unlocking the 97% gate, driving through the stone path or using the dock travel button, fallen apples, Tier 2 and 3 upgrades, The Pond, and returning to previous lawns.
- [Settings and pause](./settings-and-pause.md) covers opening/closing Settings via `Esc`, tabbed Video/Audio/Camera/Controls options, camera shake/FOV behavior, and settings persistence.
- [Developer preview and F3 menu](./developer-preview.md) covers standalone `--preview` CLI configuration, in-place `F3` live edits, free camera, unlimited battery, Restore run, save isolation, and visual screenshot capture.
