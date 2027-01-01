# Garden Journal

The journal tracks discoveries across lawns and seasons. Completed collections offer one-time rewards.

## Sub-features

- `journal-discover` records treasures, wildlife, botanicals and milestones as you mow and restore lawns.
- `journal-claim` awards coins or Season Seeds and remembers claimed rewards.
- `journal-pause` pauses play and clears unread indicators when opened.

## How to get to it (user POV)

- Press J while mowing or docked, or click Journal. Browse the four categories and click Claim on a completed collection.
- Press Esc to return to the garden.

## Driving it with verify-overgrown.sh

Preconditions: Run `.agents/skills/verify/scripts/verify-overgrown.sh doctor`. Use gamescope for the screenshot.

- Run `.agents/skills/verify/scripts/verify-overgrown.sh check --run-id feat-journal`. Require exit 0 and passes for `J opens Garden Journal modal and pauses the tree`, `already-claimed reward cannot be claimed twice`, `save/load restores exact journal discoveries and claimed rewards` and `Next Season preserves journal progress and discovers Season 2 milestone`.
- Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-shot --run-id feat-wildlife --out wildlife.png -- --journal --journal-discover=all --journal-tab=wildlife`. Inspect the Wildlife tab and its completed collection.
- Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id ID` for each ID and confirm evidence remains under `/tmp/overgrown-verify-evidence/ID/`.

## Gotchas

- A populated preview proves layout only. The check exercises Claim and verifies that the wallet gains 350 coins for Front Lawn Finds exactly once.
- Esc dismisses the journal before opening Settings.
