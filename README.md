# Overgrown

![Overgrown](assets/logo/wordmark.png)

An incremental game about cutting grass. You are a small robot mower in a garden nobody has cut in years. Built with Godot 4.8 (Forward+).

## Run

1. Run `tools/setup.sh` once. It needs Python 3, Blender 5 and Godot 4.8.
2. Run `godot --path .`

| Input | Action |
|---|---|
| WASD, arrows, or hold the left mouse button | Drive |
| Mouse wheel | Zoom |
| R | Return to the dock early |
| Space | Leave the dock |
| F11 / Esc | Toggle fullscreen / quit |

Progress saves at the dock. Add `-- --fresh` to start clean without touching the save.

## Tools

- `godot --headless --audio-driver Dummy --path . -- --check` plays the first trip with real input events and checks it.
- `godot --path . -- --demo --out=/abs/dir` plays unattended, takes screenshots and prints pacing.
- `tools/build_mower.py`, `tools/build_fence.py` and `tools/build_tree.py` rebuild the Blender models.
- `tools/build_logo.py` rebuilds the logo and icon. It needs fontTools and `rsvg-convert`. The SVGs go to `docs/logo`.

## Credits

Models, textures and sky are CC0 from Poly Haven ([list](assets/CREDITS.md)). Sounds are CC0 from Freesound ([list](assets/audio/CREDITS.md)). Icons are Phosphor (MIT). Fonts are Fraunces and Figtree (OFL). The mower, dock, fence and logo were made for this game.
