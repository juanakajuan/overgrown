# Campaign pacing

Previously, the Orchard matched the 24×24 m size of the front lawn, so players arrived near-maxed, cleared the Orchard in 2 trips (~2 min), and ended with ~25,000 unspent coins. To give the second lawn a full progression arc:

1. **Expanded Orchard (40×40 m)**: Raised `ORCHARD_HALF` from 12 m to 20 m (2.78× area, 12 fruit trees, 72 fallen apples, wider fence and restoration beds).
2. **Multi-pass overgrowth**: Orchard cells with medium toughness (`>= 140`) require 2 passes and dense brambles (`>= 195`) require 3 passes, with stepped height and color feedback and extra drag until upgraded.
3. **Tier 2 upgrades (unlocked on entering the Orchard)**: Added **Bramble Mulcher** (`bramble`, +1 overgrowth layer per pass, cap 2) and **Flow Capacitor** (`overdrive`, higher max flow and lower battery drain, cap 4), and raised Tier 2 caps on core upgrades (`blades` 8→11, `battery` 8→11, `motor` 7→10, `sharp` 4→6, `mulch` 8→10, `buddy_motor` 2→4, `buddy_blades` 2→4). Front lawn prices, stats, and Tier 1 caps stay unchanged.

## Results

Godot 4.8, three seeds per strategy (`1, 2, 3`). Each cell gives the independent median **before → after** (before = tuned Tier 1 baseline on `d236b8a`; after = 40×40 m multi-pass Orchard + Tier 2 upgrades). Times are active mowing seconds.

| Strategy | Front trips | Front seconds | Orchard trips | Orchard seconds | Total seconds | Levels bought in Orchard |
|---|---|---|---|---|---|---|
| Cheapest | 8 → 8 | 327 → 323 | 2 → 8 | 133 → 818 | 460 → 1186 | 5 → 23 |
| Crew | 9 → 9 | 387 → 382 | 2 → 9 | 133 → 790 | 520 → 1170 | 5 → 25 |
| Solo | 9 → 9 | 383 → 400 | 3 → 9 | 229 → 980 | 612 → 1387 | 5 → 18 |

All 9 campaigns reached 97% on both lawns with zero stalls. Front lawn pacing stayed unchanged (median 8–9 trips, 323–400 s). Orchard duration rose from 2–3 trips (2–4 min) to **8–9 trips (13–16 min)**, extending total active mowing from ~8–10 min to **~19.5–23 min**. Orchard upgrade purchases jumped from 45 to **199 total** across the 9 runs (with only one empty Orchard shop, on Solo seed 1), and every strategy reached `bramble` Lv 2, `overdrive` Lv 4, and Tier 2 core levels (`blades` 9–10, `battery` 9–10, `motor` 8–9, `sharp` 6, `mulch` 7–8). Median ending balance fell from 25,079 to 21,619 coins despite the 2.78× larger Orchard, because Tier 2 upgrades absorbed over 130,000 coins per run during the Orchard.

## Reproduce

Run from the project root after setup:

```sh
for strategy in cheap crew solo; do
  for seed in 1 2 3; do
    godot --headless --audio-driver Dummy --fixed-fps 60 -- \
      --campaign --strategy="$strategy" --seed="$seed" || exit 1
  done
done
```

All runs start empty and use the actual mower physics, cut maps, earnings, battery, buddies, docking and travel. The driver seeks nearby uncut grass and turns away for 1.25 seconds after five dry seconds. Cheapest buys the least expensive available item. Crew drives at 75% throttle and scores buddy prices at 15% of cost. Solo skips buddies and scores motor and blade prices at half cost. Every purchase pays full price.

The driver docks at completion and spends immediately before switching lawns. Logs include each shopping list, wallet, cumulative mowing time per lawn, final levels and stalls. A 30-minute mowing limit per lawn fails the run. Docking, browsing and fades are excluded from the time, though buddies still work during transitions. These few automated routes model continuous play. Human navigation, deliberate saving, idle buddy income and shopping time need playtesting.
