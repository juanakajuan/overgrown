# Settings and pause

The Settings modal pauses gameplay and lets the player configure Video, Audio, Camera, and Controls options, persisting changes to `settings.cfg` separately from save-game progress and applying live effects such as camera shake, audio bus volume, and VSync.

## Sub-features

- `settings-defaults` initializes VSync off, master volume at 50% (about −6.02 dB on bus 0), and camera shake at 100%.
- `settings-esc-modal` opens the centered Settings modal and pauses the scene tree on `Esc`, and closes/unpauses on `Esc` again.
- `settings-camera-shake` removes camera look-ahead and speed FOV delta when `camera_shake` is set to `0%`.
- `settings-persistence` writes changes to `user://settings.cfg` inside the isolated `XDG_DATA_HOME` and reloads them cleanly, separate from the three save slots.

## How to get to it (user POV)

- Click Settings on the title screen. During play or at the dock use the HUD Settings button or `Esc`. The Title Screen action appears only in game.
- Switch between the `Video`, `Audio`, `Camera`, and `Controls` tabs to adjust sliders, toggles, and choices.
- Press `Esc`, click × or choose Resume to close Settings and resume play.

## Driving it with verify-overgrown.sh

Preconditions:

- `verify-overgrown.sh doctor` exits `0`.

- **Verify defaults, camera shake, persistence, and Esc modal.** Run `.agents/skills/verify/scripts/verify-overgrown.sh check --run-id feat-settings`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-settings/check.log` contains `PASS` lines for `vsync defaults to off`, `master volume defaults to 50%`, `camera shake defaults to 100%`, `camera shake 0% removes look-ahead and speed FOV delta`, `settings persist and reload cleanly`, `Esc opens settings and pauses the tree`, `settings menu fills viewport and centers card`, and `Esc closes settings and unpauses the tree`.
- **Verify settings are not written in preview mode.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --run-id feat-settings-iso`. Exit code is `0` and `preview-check.log` prints `PASS standalone preview: ...`, confirming a fresh run creates no `settings.cfg` even after `Settings.save_settings()`.
- **Clean up scratch state.** Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id feat-settings` and `cleanup --run-id feat-settings-iso`. Confirm evidence logs remain.

## Gotchas

- The check uses `check_settings.cfg`. Its centering assertion checks containment. Inspect the [title captures](./title-and-slots.md) for actual placement.
- `Settings` skips `DisplayServer.window_set_mode` and `window_set_vsync_mode` calls when running under Godot's `--headless` driver, while still storing and persisting the values in `settings.cfg`.
- Under `gamescope --backend headless`, Vulkan may log `WARNING: The requested V-Sync mode Disabled is not available. Falling back to V-Sync mode Enabled.`; this is compositor behavior, not a settings bug.
- Pressing `Esc` while the F3 Developer menu is open closes the F3 menu first instead of opening Settings.
