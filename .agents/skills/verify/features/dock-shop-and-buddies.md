# Dock shop and Little Friends

Returning to the dock opens the Charging shop where the player spends coins on mower upgrades, unlocks up to two autonomous Little Friend buddies, sets each buddy's mode (`Roam`, `Edges`, `Pause`), upgrades shared buddy parts, and persists everything across reloads.

## Sub-features

- `shop-dock-return` ends a trip at the dock on `R` (or empty battery) and opens the Charging shop.
- `shop-buy-upgrade` buys an upgrade card by clicking it and updates mower stats and visual kit (e.g. Wider Blades guards).
- `buddy-unlock-and-mow` unlocks `A Little Friend`, spawns a buddy that mows even while the player is docked, and unlocks `Buddy Motors` and `Buddy Blades` only after a buddy exists.
- `buddy-modes` switches a buddy between `Roam`, `Edges` (targets the fence perimeter), and `Pause` (stops movement).
- `shop-save-reload` restores coins, upgrade levels, lawn cut mask, and buddy mode choices from the selected save slot.
- `shop-tiers` unlocks Bramble Mulcher and Flow Capacitor with the Orchard, then Reed Cutter and Hydro Turbine with The Pond.
- `shop-contracts` offers three optional challenges and tracks the active one on the HUD.
- `shop-style` lets you buy or unlock paint, decals, headlights and toppers that survive season changes.
- `shop-season` trades three restored lawns for Season Seeds and tougher grass with higher payouts. Permanent perks survive the reset.

## How to get to it (user POV)

- Press `R` while mowing (or let battery reach 0%) to return to the dock and open the `Charging` shop panel.
- Click an affordable upgrade card (`Wider Blades`, `Bigger Battery`, `Stronger Motor`, `Sharper Steel`, `Rich Mulch`, `A Little Friend`).
- Once `A Little Friend` is owned, use the `Little friends` panel on the left side of the dock screen to toggle `Roam`, `Edges`, or `Pause`, or buy `Buddy Motors` and `Buddy Blades`.
- Open Contracts, select a card and launch to track progress. Use New Board for different offers. Open Paint & Style to equip a look.
- After restoring all three lawns, choose Next Season and confirm. Spend seeds in Season Perks on Head Start Battery, Golden Grass Rate, Buddy Turbo or Harvest Multiplier.
- Press `Space` or `Enter`, or click `Back to the grass` to launch the next trip.

## Driving it with verify-overgrown.sh

Preconditions:

- `verify-overgrown.sh doctor` exits `0`.
- For visual verification of upgrade kits and buddies, `gamescope` is available.

- **Verify docking, shop purchase, buddies, and save reload.** Run `.agents/skills/verify/scripts/verify-overgrown.sh check --run-id feat-shop`. Exit code is `0` and `/tmp/overgrown-verify-evidence/feat-shop/check.log` contains `PASS` lines for `the trip ends at the dock`, `clicking a card buys it`, `buddy parts need a buddy`, `the little friend mows while docked`, `buddy upgrades stay below player stats`, `pause stops the buddy`, `a save restores coins, upgrades and the lawn`, `dock choice and motor survive reload`, and `edges heads for the fence`.
- **Check the other dock tabs in the same log.** Look for `dock Contracts tab opens with 3 cards`, `HUD contract tracker is visible while mowing with active contract`, `buying Meadow Sage deducts 250 coins`, `Next Season advances to Season 2 and awards 3 Season Seeds` and `all four permanent perks can be bought`.
- **Verify upgrade visuals and active buddies.** Run `.agents/skills/verify/scripts/verify-overgrown.sh preview-shot --run-id feat-shop-vis --out blades-buddies.png -- --lawn=front --progress=40 --blades=4 --battery=3 --buddies=2`. Exit code is `0`, `preview-shot.log` prints `PREVIEW lawn=front progress=40 ... &"blades": 4, &"battery": 3 ... &"buddy": 2`, and `/tmp/overgrown-verify-evidence/feat-shop-vis/blades-buddies.png` renders the upgraded mower and buddies.
- **Verify economy balance with buddies.** Run `.agents/skills/verify/scripts/verify-overgrown.sh campaign --strategy crew --seed 1 --run-id feat-shop-camp`. Exit code is `0` and `campaign.log` prints `RESULT crew 1 front ...`, `RESULT crew 1 orchard ...` and `RESULT crew 1 pond ...`.
- **Clean up scratch state.** Run `.agents/skills/verify/scripts/verify-overgrown.sh cleanup --run-id feat-shop` (and any visual/campaign run IDs). Confirm evidence files remain.

## Gotchas

- `Buddy Motors` and `Buddy Blades` cannot be bought until `A Little Friend` is at level 1 or higher.
- Buddy Motors and Blades cap at levels 2, 4 and 5 across the three tiers. Each starts at 62% of the player stat, plus 7 percentage points per part level and 8 per Buddy Turbo level.
- Next Season resets coins, standard upgrades, buddies and lawn progress. The journal and cosmetics carry over.
- Add `--wait=4.5` to the preview flags if you need visible buddy tracks.
