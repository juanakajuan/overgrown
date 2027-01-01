# Orchard and lawn travel

Reaching 97% on the front lawn opens the fence gate to the Orchard, letting the player drive through the stone path or switch lawns at the dock, mow fallen apples and Orchard finds, earn the golden apple and 1,500 coins at 97% Orchard completion, and return to the front lawn or travel onward to The Pond. Each lawn keeps its own progress.

## Sub-features

- `orchard-gate-unlock` keeps the gate closed below 97% and opens it at 97% (including when loading a legacy pre-Orchard 97% save).
- `orchard-path-travel` enters a fresh Orchard when driving north through the open gate while carrying wallet, upgrades, and buddies.
- `orchard-apples-and-finds` awards extra coins and flow for mowing fallen apples, discovers Orchard treasures, and prevents double-paying on revisit.
- `orchard-dock-switch` switches between lawns via the dock travel button while preserving each lawn's cut mask and finds.
- `orchard-completion-and-return` awards the golden apple and 1,500 coins once at 97% Orchard (`Harvest complete`), opens the north gate to The Pond, and returns through the front gate when reversing the path.
- `pond-travel` opens Tier 3, offers two dock destinations and preserves reeds, cuts and finds on revisit.
- `pond-restoration` rewards harvesting reeds, excludes deep water from mowing and gives a golden lotus and 3,000 coins at 97%.

## How to get to it (user POV)

- Clear at least 97% of the front lawn so the north gate opens.
- Drive north along the stone path through the open gate, or click the lawn travel button on the dock screen.
- In the Orchard, mow fallen apples and grass to 97% for the golden apple and 1,500 coins.
- Drive north through the restored Orchard to The Pond. Cross the central bridge, push through reeds and mow dense bog in repeated passes. Drive south to return to the Orchard or use either dock destination.
- Return to the front lawn either via the dock travel button or by driving south past the Orchard dock back through the entrance.

## Driving it with verify-overgrown.sh

Preconditions:

- `verify-overgrown.sh doctor` exits `0`.
- For visual Orchard capture, `gamescope` is available.

- **Verify gate unlock, travel, apples, completion, and return.** Run `.agents/skills/verify/scripts/verify-overgrown.sh check --run-id feat-orchard`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-orchard/check.log` contains `PASS` lines for `the gate starts closed`, `legacy 97% save opens the gate`, `driving through enters a fresh Orchard`, `wallet, upgrades and buddies travel`, `apple pays and boosts flow`, `resume restores Orchard, Tier 2, finds and picked fruit`, `dock returns to the original lawn`, `revisit keeps progress without repaying fruit or finds`, `Orchard completion earns the golden apple and unlocks Pond`, `completed Orchard pays only once`, `driving north from completed Orchard enters a fresh Pond`, `Reed Cutter improves marsh speed`, `Pond completion earns golden lotus and 3000 coins`, `driving south from Pond returns to Orchard north gate`, and `reversing the path returns through the front gate`.
- **Capture rendered completed Orchard.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-shot --run-id feat-orchard-vis --out orchard-100.png -- --lawn=orchard --progress=100 --max-upgrades`. Exit code is `0`, `preview-shot.log` prints `PREVIEW lawn=orchard progress=100 ...`, and `/tmp/overgrown-verify-evidence/feat-orchard-vis/orchard-100.png` shows the completed Orchard and golden apple at the dock.
- **Clean up scratch state.** Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id feat-orchard` and `cleanup --run-id feat-orchard-vis`. Confirm logs and PNG remain.

## Gotchas

- The unlock threshold is `97%` (`Game.GOAL = 0.97`), not `100%`. Testing with `--progress=96` keeps the gate closed and hides the golden apple.
- Driving onto the gate threshold can graze the edge of the path; `check.gd` snapshots the wallet and mask after crossing the threshold before comparing on return.
- Completing the Orchard must pay the 1,500-coin reward only once; reloading a completed Orchard save must not pay again.
