<img src="docs/logo/icon.png" alt="Overgrown logo" width="160">

# Overgrown

An incremental game about cutting grass. You are a small robot mower in a garden nobody has cut in years. Built with Godot 4.8 (Forward+).

## Run

1. Run `tools/setup.sh` once. It needs Python 3, Blender 5 and Godot 4.8. In a git worktree it copies assets and the import cache from the main checkout.
2. Run `godot --path .`

| Input | Action |
|---|---|
| WASD, arrows, or hold the left mouse button | Drive |
| Mouse wheel | Zoom |
| R | Return to the dock early |
| Space | Leave the dock |
| F11 / Esc | Toggle fullscreen / settings |

At 97% on the front lawn, follow the stone path through the fence to the Orchard. To return, follow the path back past the Orchard dock and through the entrance. You can also switch lawns at the dock. Coins and upgrades travel with you. Each lawn keeps its own cuts and finds.

Wider Blades adds side guards with steel rims at level 4 and gold rims at level 7. Bigger Battery level 3 adds Eco packs. They glow mint when driving across mowed ground at half battery drain.

Mow fallen apples for extra coins and flow. Clear 97% of the Orchard for a golden apple at the dock and 1,500 coins.

Progress saves at the dock, when you finish a lawn and when you switch lawns. Add `-- --fresh` to start clean without touching the save.

## Developer preview

Press **F3** from the title, mower or dock in a debug build to open the developer menu in place. You can also launch a standalone session directly with `godot --audio-driver Dummy --path . -- --preview`.

To drive a robot prototype, add `--shell=clover`, `--shell=rivet`, `--shell=pip`, or `--shell=basil` to the standalone preview command. These shells use the stock drivetrain and are designed for the default paint and equipment. Omit the flag for the original mower.

Changes apply immediately in real time without restarting your run. Pick a lawn, drag restoration percentage, adjust upgrade levels, or toggle unlimited battery and free camera, then choose **Close** (or press F3 / Esc) to keep playing. Set A Little Friend to 1 or 2 to see the buddy upgrades. Use 97% for the open gate or golden apple.

- Your first edit in a live run snapshots the current state and pauses saving so real saves and settings never write to disk.
- Choose **Restore run** to undo temporary edits, return to your exact pre-F3 state and re-enable saving.
- Unlimited battery stops drain and refills charge. R still docks.
- Free camera parks your mower. WASD flies, Q/E lowers/raises, right drag looks around. Buddies keep working.

### Start a configured preview

```sh
godot --audio-driver Dummy --path . -- --preview \
  --lawn=orchard --progress=100 --max-upgrades --buddies=2 --free-camera
```

With any preview option, the game applies the setup immediately and prints the starting state. Press F3 to adjust it. Bare `--preview` opens the menu as usual.

- `--lawn=front` or `--lawn=orchard`, `--progress=0` through `100` (whole percent), `--free-camera`, `--unlimited-battery`.
- `--max-upgrades` sets every level to its cap. Explicit levels override it in any order. Use `--blades=4`, `--battery=3`, `--motor=2`, `--sharp=1`, `--mulch=1`, `--buddies=0`, `--buddy_motor=1` or `--buddy_blades=2`. Unspecified values default to the front lawn, zero progress and upgrades, and both toggles off.
- `--screenshot=/absolute/path/shot.png` saves one frame after 4.5 seconds of play and exits. Use an existing directory. Active buddies may mow during that time. Invalid options exit with code 2 and capture failures exit with code 1.

For a silent Linux capture without a desktop window, use Gamescope. Godot’s own `--headless` driver skips rendering.

```sh
gamescope --backend headless -W 1600 -H 900 -w 1600 -h 900 -- \
  godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
  --preview --lawn=front --progress=55 --blades=4 --screenshot=/tmp/front.png
```

## Desktop export

`export_presets.cfg` defines release presets for **Linux** (`build/linux/overgrown.x86_64`) and **Windows Desktop** (`build/windows/overgrown.exe`) with embedded PCK archives and dev-only directories excluded.

```sh
sh tools/export.sh linux    # Linux x86_64
sh tools/export.sh windows  # Windows x86_64
sh tools/export.sh all      # Both desktop targets
```

Requires Godot 4.8 export templates installed for the matching Godot version (`Editor → Manage Export Templates`).

## Tools

- `tools/check.sh` checks the first trip, legacy saves and travel between lawns.
- `godot --headless --audio-driver Dummy --fixed-fps 60 -- --preview --check-preview` checks preview controls and save isolation.
- `godot --headless --audio-driver Dummy --fixed-fps 60 -- --campaign --strategy=cheap --seed=1` simulates both lawns. See [campaign measurements](docs/campaign.md).
- `godot --path . --fixed-fps 30 -- --demo --out=/abs/dir` plays unattended, takes screenshots and prints pacing. `--fixed-fps` renders only the frames the run needs. Leave it out when you measure frame rate.
- `tools/build_mower.py`, `tools/build_fence.py` and `tools/build_tree.py` rebuild the Blender models.

## Credits

Models, textures and sky are CC0 from Poly Haven ([list](assets/CREDITS.md)). Sounds are CC0 from Freesound ([list](assets/audio/CREDITS.md)). Icons are Phosphor (MIT). Fonts are Fraunces and Figtree (OFL). The mower, dock and fence were made for this game.
