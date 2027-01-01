# Campaign pacing

## Lawn 2 (The Orchard) & Tier 2

Previously, the Orchard matched the 24×24 m size of the front lawn, so players arrived near-maxed, cleared the Orchard in 2 trips (~2 min), and ended with ~25,000 unspent coins. To give the second lawn a full progression arc:

1. **Expanded Orchard (40×40 m)**: Raised `ORCHARD_HALF` from 12 m to 20 m (2.78× area, 12 fruit trees, 72 fallen apples, wider fence and restoration beds).
2. **Multi-pass overgrowth**: Orchard cells with medium toughness (`>= 140`) require 2 passes and dense brambles (`>= 195`) require 3 passes, with stepped height and color feedback and extra drag until upgraded.
3. **Tier 2 upgrades (unlocked on entering the Orchard)**: Added **Bramble Mulcher** (`bramble`, +1 overgrowth layer per pass, cap 2) and **Flow Capacitor** (`overdrive`, higher max flow and lower battery drain, cap 4), and raised Tier 2 caps on core upgrades (`blades` 8→11, `battery` 8→11, `motor` 7→10, `sharp` 4→6, `mulch` 8→10, `buddy_motor` 2→4, `buddy_blades` 2→4). Front lawn prices, stats, and Tier 1 caps stay unchanged.

## Lawn 3 (The Pond) & Tier 3

With Tier 2 gear carried out of the Orchard, the original 32×32 m single-pass Pond (with `reed_cutter` already maxed as a Tier 1 upgrade) finished in 1–2 trips (~2–4 min) with ~50,000–100,000 unspent coins. To make The Pond a full 8–10 trip finale:

1. **Expanded Pond (48×48 m)**: Raised `Pond.HALF` from 16 m to 24 m (`Pond.SIZE = 54.0`, 2.25× area) with scaled water channels, central bridge, east footbridge, 7-stone west crossing, 6 weeping trees, 54 tall reed clumps, and expanded wetland restoration (lily pads, lotus blooms, frogs, dragonflies).
2. **Multi-pass wetland overgrowth & battery load**: Pond sedge (`>= 155`), thick marsh (`>= 188`), and deep bog (`>= 218`) require 6 / 9 / 12 base passes (2–3 passes even with Tier 2 `cut_power = 3`), with stepped visual height/bog tint feedback and damp wetland battery load (`1.65×` damp / `1.88×` shallows, mitigated by Reed Cutter).
3. **Tier 3 upgrades (unlocked on entering The Pond)**: Moved **Reed Cutter** (`reed_cutter`, cap 4, marsh speed & reed slicing/bonus) to Tier 3, added **Hydro Turbine** (`hydro_turbine`, cap 3, +1 cut power & +25% flow gain per level with rear fender turbine pods), and raised Tier 3 caps across core, Tier 2, and buddy upgrades (`blades` 11→13, `battery` 11→13, `motor` 10→12, `sharp` 6→9, `mulch` 10→12, `bramble` 2→4, `overdrive` 4→6, `buddy_motor` 4→5, `buddy_blades` 4→5).

## Results (Full 3-Lawn Campaign)

Godot 4.8, three seeds per strategy (`1, 2, 3`), 60 Hz fixed-step. Each cell gives the independent median **before → after** (before = `f1498e1` 3-lawn baseline with 32×32 m single-pass Pond; after = 48×48 m multi-pass Pond + Tier 3 upgrades). Times are active mowing seconds.

| Strategy | Front trips | Front s | Orchard trips | Orchard s | Pond trips | Pond s | Total s (min) |
|---|---|---|---|---|---|---|---|
| Cheapest | 8 → 8 | 332 → 326 | 10 → 10 | 1030 → 1010 | 1 → 8 | 128 → 649 | 1488 → 2006 (33.4 min) |
| Crew | 10 → 10 | 413 → 402 | 10 → 9 | 916 → 843 | 2 → 8 | 150 → 751 | 1479 → 2009 (33.5 min) |
| Solo | 9 → 9 | 394 → 387 | 11 → 9 | 1072 → 918 | 2 → 10 | 261 → 1020 | 1726 → 2343 (39.0 min) |

All 9 campaigns reached 97% on all three lawns with zero stalls and only one empty Pond shop across all 9 runs (`solo` seed 3). Pond finale duration rose from 1–2 trips (2–4 min) to **8–10 trips (11–17 min)**, extending total active mowing from ~25–29 min to **33.4–39.0 min**. Every strategy unlocked and invested deeply in Tier 3 (`bramble` Lv 4, `hydro_turbine` Lv 3, `reed_cutter` Lv 3, `sharp` Lv 9, `overdrive` Lv 4–5, `battery` Lv 10–11, `buddy_motor`/`buddy_blades` Lv 5), cutting median ending unspent coins from ~75,673 to ~24,396 despite the 2.25× larger Pond.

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
