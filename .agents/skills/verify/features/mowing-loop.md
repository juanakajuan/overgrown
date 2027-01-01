# Core mowing loop

The core mowing loop lets the player wake the mower from the title screen, drive with keyboard or mouse to cut overgrown grass, earn coins and flow, uncover hidden treasures, clear brush passages, follow late-stage patch guides, and reach 100% completion.

## Sub-features

- `mow-wake` starts a new garden with Play or resumes the latest slot with Continue.
- `mow-weather` cycles through Clear, Morning Dew (extra coins and flow) and Gentle Rain (drag and rain ambience) across trips. Lighting warms toward 97%.
- `mow-feedback` chimes at flow milestones and plays a drop cue when flow runs out.
- `mow-drive-input` drives forward with `W` and steers toward the cursor while holding left mouse button.
- `mow-cut-and-pay` cuts grass cells, awards coins, and discovers the garden gnome straight ahead of start.
- `mow-routes-brush` blocks the starter mower on brush piles until pushed through, persists cleared brush on reload, clears on contact with Sharper Steel, and doubles gold bonus with Rich Mulch.
- `mow-patch-guide` shows beacons and a HUD pointer while mowing from 90% until the last patch is cleared. Decimal precision starts at 95%.

## How to get to it (user POV)

- Choose Play, Continue or a garden in [Save Slots](./title-and-slots.md). Watch the weather indicator as you start successive trips.
- Drive with `WASD`, arrow keys, or by holding the left mouse button; scroll the mouse wheel to zoom; press `R` to return to the dock early.
- When mowing reaches 90%, follow the pulsing 3D beacons and HUD edge pointer to the last uncut patches.

## Driving it with verify-overgrown.sh

Preconditions:

- `verify-overgrown.sh doctor` exits `0`.
- For visual trip capture, `gamescope` is available.

- **Run real-input mowing check.** Run `.agents/skills/verify/scripts/verify-overgrown.sh check --run-id feat-mow`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-mow/check.log` contains `PASS` lines for `playing Slot 1 transitions cleanly from Title Screen into MOWING`, `crossing first flow tier chimes once`, `Morning Dew boosts fresh-cut coins and flow`, `Gentle Rain applies wet grass drag and raises rain ambience`, `W drives up the screen`, `driving cuts grass and pays`, `the gnome is straight ahead of the start`, `holding the mouse drives toward it`, `brush blocks the starter mower`, `pushing clears a passage`, `cleared brush stays gone after reload`, `brush cutter clears on contact`, `collector doubles the golden bonus`, `patch beacon shows for the remaining patch`, `progress label shows decimal precision above 95%`, `patch guide HUD pointer is visible`, and `a fully mown lawn is exactly 100% (1.0000) and wins`.
- **Capture rendered trip frames.** Run `.agents/skills/verify/scripts/verify-overgrown.sh demo --render --run-id feat-mow-vis -- --trips=1 --shots=2`. Exit code is `0`, `demo.log` prints `SHOT intro`, `SHOT trip0_0`, `SHOT trip0_1`, `TRIP 0`, and `SHOT shop0`, and `/tmp/overgrown-verify-evidence/feat-mow-vis/` contains valid 1600x900 PNGs.
- **Clean up scratch state.** Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id feat-mow` and `cleanup --run-id feat-mow-vis`. Confirm logs and PNGs still exist in `/tmp/overgrown-verify-evidence/`.

## Gotchas

- The automated intro accepts any key. Normal startup uses the title menu. The muted check verifies audio triggers and bus state only.
- Godot can print `WARNING: ... ObjectDB instances were leaked at exit` and `ERROR: ... resources still in use at exit` during shutdown in headless mode; check exit code `0` and the `PASS`/`FAIL` lines rather than grepping blindly for `ERROR`.
- `--fixed-fps 30` in `demo --render` renders only the frames needed for the run; do not treat its `fps=` log value as a live uncapped framerate benchmark.
- Cutting grass on already-mown cells pays zero gold; route gold assertions require fresh cuts.
