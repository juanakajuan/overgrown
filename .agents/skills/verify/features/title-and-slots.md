# Title and save slots

Play starts a fresh garden in Slot 1. Continue resumes the most recently updated garden. Save Slots lets you manage three independent gardens.

## Sub-features

- `title-start` shows a lawn flyover and the most recent garden summary.
- `slot-manage` shows each garden's progress, supports deletion and asks before replacing an occupied slot.
- `slot-migrate` moves legacy `overgrown.json` into Slot 1 if that slot is empty.
- `title-return` saves the current garden and stops play.

## How to get to it (user POV)

- Choose Play or Continue on startup. Select Save Slots to play a specific garden, start a New Game or Delete a slot. Cancel or press Esc to back out of a confirmation.
- Open Settings during play and choose Title Screen. Settings and Quit are also available from the title.

## Driving it with verify-overgrown.sh

Preconditions: Run `.agents/skills/verify/scripts/verify-overgrown.sh doctor`. Use fresh run IDs and gamescope for captures.

- Run `.agents/skills/verify/scripts/verify-overgrown.sh check --run-id feat-slots`. Require exit 0 and `check.log` passes for `legacy overgrown.json migrates into Slot 1`, `deleting Slot 2 removes only Slot 2` and `playing Slot 1 transitions cleanly from Title Screen into MOWING`.
- Run `.agents/skills/verify/scripts/verify-overgrown.sh title-shots --run-id feat-title`. Inspect Continue, two populated cards and one empty card, the Slot 2 delete prompt and the in-game Title Screen action in the four PNGs.
- Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id ID` for each ID. Confirm logs and captures remain under `/tmp/overgrown-verify-evidence/ID/`.

## Gotchas

- Never run the title capture fixture against real data. It replaces two slots and deletes the third.
- The automated intro skips the normal title. The slot check returns to it later and emits the play signal directly.
