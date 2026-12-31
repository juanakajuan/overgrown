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

## Tools

- `godot --headless --audio-driver Dummy --path . -- --check` checks the first trip, legacy saves and travel between lawns.
- `godot --path . -- --demo --out=/abs/dir` plays unattended, takes screenshots and prints pacing.
- `tools/build_mower.py`, `tools/build_fence.py` and `tools/build_tree.py` rebuild the Blender models.

## Credits

Models, textures and sky are CC0 from Poly Haven ([list](assets/CREDITS.md)). Sounds are CC0 from Freesound ([list](assets/audio/CREDITS.md)). Icons are Phosphor (MIT). Fonts are Fraunces and Figtree (OFL). The mower, dock and fence were made for this game.
