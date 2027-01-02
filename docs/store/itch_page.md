# Overgrown — itch.io Store Page Copy & Launch Kit

## Short Tagline (itch.io Short Description)
A cozy 3D robot mowing game: restore four overgrown gardens, recruit hat-wearing mower buddies, and watch wildlife return.

---

## Page Body (Markdown / HTML-Ready)

### Wake up. Roll out. Bring the garden back to life.

**Overgrown** is a cozy 3D lawn-restoration game where a small robot mower wakes up in an estate nobody has cut in years. Carve crisp lawn stripes, clear thick brush and brambles, uncover tucked-away garden treasures, and watch wildflowers, birds, frogs, and luna moths return as every yard blooms back to health.

Play at your own pace—no fail states, no rush, just warm golden-hour sunlight and satisfying mowing lines.

---

### What's Inside

- **4 Handcrafted Estates to Restore** — Progress from the **Front Lawn** to **The Orchard** (apple trees & dense brambles), **The Pond** (wooden bridges, lily pads & tall marsh reeds), and **The Greenhouse** (glass conservatory, tangled ivy & mid-lawn solar recharge pads).
- **Upgrades, Cosmetics & Buddy Hats** — Upgrade your blades, battery, motor, sharpness, mulch payout, and specialized Tier 2–4 tools. Recruit up to **2 autonomous mower buddies**, pick their roles (*Roam, Edges, Sweeper, Hunter*), and customize their paint & hats!
- **Zen / Sandbox Free-Mow Mode** — Jump straight into 3 free-mow templates (*Sunlit Meadow*, *Hedge Maze*, *Stripe Canvas*) with infinite battery, live weather & golden-hour sliders, mower speed/size presets, and instant regrow—kept completely separate from your campaign saves.
- **Seasonal Prestige ("Next Season")** — Complete all 4 lawns to roll into Season 2+ with permanent Season Perks and fresh seasonal palettes.
- **18 Achievements & Garden Journal** — Collect wildlife, treasures, contracts, and all 18 trophies in your Garden Journal, plus capture postcards in **Photo Mode** and watch your restoration **Timelapse**.
- **Controller, Steam Deck & Accessibility Ready** — Full keyboard/mouse + gamepad support with automatic controller glyphs, 1280×720 / 1280×800 layout fit, customizable scaled cursors, reduced camera shake, and 3 crash-safe save slots.

---

### Controls

| Input | Action |
|---|---|
| `WASD` / Arrow keys / Hold Left Click / Left Stick | Drive |
| Mouse wheel | Zoom |
| `R` | Return to dock |
| `Space` / `Enter` | Leave dock |
| `J` | Garden Journal & Trophy Shelf |
| `P` | Photo Mode |
| `Esc` | Settings & Pause |
| `F11` | Toggle Fullscreen |

---

## itch.io Metadata & Classification

- **Classification**: Games
- **Kind of project**: Downloadable (DRM-free native builds)
- **Release status**: Released (v1.0.0)
- **Genre**: Simulation
- **Tags** (max 10 on itch.io):
  1. `cozy`
  2. `relaxing`
  3. `3d`
  4. `cute`
  5. `robots`
  6. `gardening`
  7. `sandbox`
  8. `wholesome`
  9. `godot`
  10. `singleplayer`
- **Input methods**: Keyboard, Mouse, Gamepad (Xbox / PlayStation / Switch / Steam Deck)
- **Accessibility features**: Configurable camera shake, high-visibility custom cursors (scalable up to 150%), independent audio sliders (Master / SFX / Music / Ambience), no time limits or fail states.
- **Suggested Theme Palette** (matches in-game `scripts/ui.gd`):
  - Background: `#f6ecd6` (Warm Paper)
  - Card / Content BG: `#fffaf0` (Cream)
  - Text: `#2b3022` (Dark Ink)
  - Link / Accent Button: `#e2592e` (Coral)

---

## itch.io Launch Checklist

Reproduce cover & banner art with `python3 tools/build_store_assets.py` (outputs to `/home/juanix/Pictures/overgrown-store-art/`):

- [x] `itch_cover.png` — `630×500` (RGB PNG)
- [x] `itch_banner.png` — `960×280` (RGB PNG)
- [x] 5× 1920×1080 gameplay screenshots from `/home/juanix/Pictures/overgrown-v1-kit/`
- [x] Animated GIF preview (`overgrown_timelapse.gif`) for store sidebar / embed
- [ ] Upload `overgrown-v1.0.0-linux-x86_64.tar.gz` (Linux) and `overgrown-v1.0.0-windows-x86_64.zip` (Windows) + `SHA256SUMS.txt`
- [ ] Confirm DRM-free build runs cleanly with zero Steamworks dependency (`SteamBridge` is a verified no-op when Steam is absent)
