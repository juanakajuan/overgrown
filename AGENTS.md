# Overgrown Agent Rules

Follow these project rules on every task in this repository:

1. **Free CC0 Assets First**
   - Check and fetch free CC0 assets first (Poly Haven via `tools/fetch_assets.py`) for props, flora, textures, architecture, and audio.
   - Generate procedural meshes or primitives only as a last resort when no suitable CC0 asset exists.

2. **Visual Proof Required**
   - Capture actual Vulkan Forward+ screenshots (1600×900, before/after where useful) for every visible change using isolated preview/CLI flags (`.agents/skills/verify/scripts/verify-overgrown.sh`).
   - Report the absolute screenshot paths back to the coordinating thread.

3. **Windows-Only Release Builds**
   - Target Windows release builds (`overgrown-<version>-windows-x86_64.zip`, run natively on Windows and via Proton on Linux/Steam Deck).
   - Do not build native Linux release archives or Web builds unless explicitly requested.
