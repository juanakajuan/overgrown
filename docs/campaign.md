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

## Lawn 4 (The Greenhouse) & Tier 4

With Tier 3 gear carried out of The Pond (`bramble` Lv 4, `hydro_turbine` Lv 3, `cut_power = 8`), Lawn 4 (The Greenhouse, 36×36 m conservatory with four raised planter beds, cobblestone walkways, and four solar recharge pads) hit two issues in the initial `966f2fc` 4-lawn baseline:

1. **Greenhouse steering oscillation**: `Mower.steer_self()` only widened its multi-pass target reach and avoided mid-ring obstacles for `lawn.pond`, leaving Greenhouse autopilot and buddies oscillating at `0.15 m` reach and driving into raised planter beds (26–71 escape turns per run, causing `solo` seeds 1 and 2 to hit the 1,800 s per-lawn timeout).
2. **Conservatory overgrowth & Tier 4 pacing**: Once steering was fixed, the original `7 / 12 / 16` pass thresholds and `1.72×` battery load let `cheap`/`crew` clear Greenhouse in 2–3 trips (~3–4 min) with >95,000 unspent coins.

To make The Greenhouse a clean **6–8 trip finale** (`cheap`/`crew`) and **10 trips** (`solo`) with zero stalls or timeouts:

1. **Multi-pass steering & planter avoidance (`scripts/mower.gd`)**: Extended `steer_self()`'s multi-pass reach and short-ring skip to `lawn.greenhouse`, and skipped short-ring targets whose midpoint intersects `Greenhouse.is_planter()`, cutting median Greenhouse escape turns from 34 / 26 / 71 to 5 / 14 / 8.
2. **Multi-pass conservatory ivy & humid battery load (`scripts/greenhouse.gd`)**: Tuned `IVY_TOUGH` (`>= 156`), `TANGLE_TOUGH` (`>= 184`), and `CANOPY_IVY_TOUGH` (`>= 212`) to **12 / 18 / 26** base passes with `0.64` base toughness, and raised humid conservatory battery drain to `2.45×` (mitigated by `-0.16×` per `solar_canopy` level, floor `1.65×`, and `0.0×` while charging on Solar Pads).
3. **Tier 4 upgrade curve (`scripts/game.gd`)**: Adjusted `vine_shears` (`base 9,500`, `growth 2.15`, cap 4) and `solar_canopy` (`base 10,500`, `growth 2.15`, cap 4) so strategies invest through Tier 4 (`vine_shears` Lv 2–3, `solar_canopy` Lv 2–3, `buddy_motor`/`buddy_blades` Lv 6, `sharp` Lv 10) across the finale.

## Results (Full 4-Lawn Campaign)

Godot 4.8, three seeds per strategy (`1, 2, 3`), 60 Hz fixed-step. Each cell gives the independent median **before → after** (before = `966f2fc` combined `main` 4-lawn baseline, where `solo` seeds 1 and 2 timed out at 1,800 s in Greenhouse; after = Greenhouse multi-pass steering fix + conservatory ivy/battery & Tier 4 tuning). Times are active mowing seconds.

| Strategy | Front | Orchard | Pond | Greenhouse | Total s (min) |
|---|---|---|---|---|---|
| Cheapest | 8t / 342 s → 8t / 342 s | 9t / 944 s → 9t / 956 s | 8t / 676 s → 7t / 643 s | 6t / 845 s → 6t / 430 s | 2817 → 2373 (39.5 min) |
| Crew | 10t / 401 s → 10t / 417 s | 10t / 862 s → 9t / 828 s | 9t / 732 s → 9t / 745 s | 6t / 922 s → 8t / 552 s | 2887 → 2557 (42.6 min) |
| Solo | 9t / 402 s → 9t / 398 s | 9t / 956 s → 9t / 891 s | 10t / 1004 s → 10t / 1052 s | 11t / 1800 s* → 10t / 902 s | 4243* → 3253 (54.2 min) |

*\*Baseline `solo` seeds 1 and 2 hit the 1,800 s per-lawn limit in Greenhouse due to the steering oscillation bug (71 median escape turns).*

All 9 tuned 4-lawn campaigns reached 97% on Front Lawn, Orchard, Pond, and Greenhouse with **0 stalls** and **0 timeouts**. Greenhouse finishes in **6 trips** on `cheap` (6, 6, 6), **8 median trips** on `crew` (9, 7, 8), and **10 median trips** on `solo` (11, 10, 10), for a full 4-lawn active mowing time of **39.5–54.2 min** across strategies.

## Reproduce

Run from the project root after setup:

```sh
.agents/skills/verify/scripts/verify-overgrown.sh campaign-matrix \
  --strategies "cheap crew solo" --seeds "1 2 3" --hz 60 --jobs 3 --run-id verify-4lawn
```

Or invoke Godot directly:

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
