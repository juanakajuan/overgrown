# Campaign pacing

At the front gate the median mower already had maximum blades, battery and motor. Solo players ran out of upgrades before the last Orchard trip in all three baseline runs. To leave useful purchases for the Orchard, raise the price growth factors for blades (1.75 → 2.05), battery (1.65 → 1.95), motor (1.8 → 2.1), mulch (1.85 → 2) and buddies (3 → 5). First prices, stats and rewards stay unchanged.

## Results

Godot 4.8, three seeds per strategy per price set. Each cell gives the independent median before → after. Times are active mowing seconds.

| Strategy | Front trips | Front seconds | Orchard trips | Orchard seconds | Total seconds | Levels bought in Orchard |
|---|---|---|---|---|---|---|
| Cheapest | 7 → 8 | 321 → 327 | 2 → 2 | 89 → 133 | 419 → 460 | 3 → 5 |
| Crew | 9 → 9 | 352 → 387 | 2 → 2 | 119 → 133 | 471 → 520 | 6 → 5 |
| Solo | 8 → 9 | 328 → 383 | 3 → 3 | 181 → 229 | 517 → 612 | 1 → 5 |

All 18 campaigns reached 97% on both lawns. Across nine runs each, the median front-gate blade/battery/motor levels fell from 8/8/7 to 6/7/6. Orchard purchases rose from 32 to 45 total. Empty shops fell from four to three, with none in the tuned Orchard. No unfinished trip gained under one percentage point. Dry-spell turns rose from 12 to 17. Solo took the largest time penalty. The Orchard still takes just two trips with buddies, and the tuned median ending balance is 25,079 coins. The final trip has no further spending opportunity in this model.

## Reproduce

Run from the project root after setup. For baseline prices use the same harness with only `scripts/game.gd` from `1f7db80`.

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
