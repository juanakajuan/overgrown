# Overgrown — Steam Store Page Copy & Launch Kit

## Short Description (Steam Capsule / Header Blurb — 248 / 300 chars)
A small robot mower wakes up in a garden nobody has cut in years. Carve crisp lawn stripes across four sprawling estates, recruit hat-wearing mower buddies, unlock upgrades, and watch wildlife return at your own cozy pace.

---

## About This Game

**A quiet estate, a humming blade, and tall grass waiting to be tamed.**

**Overgrown** is a cozy, tactile 3D lawn-restoration game about turning wild, forgotten gardens back into sunlit sanctuaries—one satisfying strip at a time. Drive out from your charging dock, carve clean mowing lines through waist-high grass, uncover hidden garden treasures, and watch flowers, butterflies, songbirds, and frogs return as the grounds come back to life.

No timers. No fail states. Just the gentle rhythm of blades, breeze, and progress.

### Key Features

- **Four Distinct Restorable Lawns**
  - **Front Lawn** — A sunlit suburban yard choked with overgrown grass, brush piles, and forgotten garden ornaments.
  - **The Orchard** — Golden-hour apple trees, multi-pass thorny brambles, and fallen fruit that fuels your mowing flow.
  - **The Pond** — Wooden bridges, stepping stones, shallow marsh edges, and tall reeds that bloom with lily pads, lotus flowers, frogs, and dragonflies as you clear them.
  - **The Greenhouse** — A sprawling glass conservatory with raised planter beds, tangled ivy vines, mid-lawn solar recharge pads, hummingbirds, and luna moths.
- **Tactile Upgrades & Flow** — Expand your blade width, battery capacity, motor speed, steel sharpness, and mulch payout across 4 tiers of upgrades—from Bramble Mulcher and Hydro Turbine to Vine Shears and Solar Canopy.
- **Buddy Crew & Buddy Hats** — Recruit up to two autonomous robot mower buddies who keep trimming even while you're docked. Assign specialized roles (**Roam**, **Edges**, **Sweeper**, **Hunter**) and dress them up with custom paints and adorable hats (Straw Hat, Sprout Cap, and more).
- **Zen / Sandbox Free-Mow Mode** — Launch straight from the title screen into three free-mow templates (**Sunlit Meadow**, **Hedge Maze**, **Stripe Canvas**) with infinite battery, live weather & golden-hour controls, mower size presets, and instant grass regrowth—100% isolated from your campaign saves.
- **Seasonal Prestige ("Next Season")** — Restore all four estates to advance into Season 2 and beyond, earning permanent Season Perks and fresh seasonal palettes while keeping your cosmetics and journal progress.
- **18 Achievements & Garden Journal Trophy Shelf** — Track milestones across mowing, fieldcraft, style, and mastery with non-blocking gold toasts, a full Trophy Shelf inside the Garden Journal, and optional Steamworks achievement sync (`scripts/steam_bridge.gd`).
- **Dynamic Weather, Contracts, Photo Mode & Timelapse** — Mow through Clear skies, Morning Dew bonuses, and Gentle Rain, complete rotating Mowing Contracts, frame postcard shots in Photo Mode, and replay your restoration as a timelapse.
- **Steam Deck & Controller Ready** — Full gamepad support with automatic Xbox / PlayStation / Nintendo / Steam Deck button glyphs, clean 1280×720 & 1280×800 UI scaling, and 3 crash-safe atomic save slots.
- **Cozy Accessibility Options** — Reduced camera shake, customizable high-contrast custom cursors with resolution scaling, UI readability options, and separate Master / SFX / Music / Ambience volume sliders.

---

## Steam Metadata & Tags

- **Primary Genre**: Casual, Indie, Simulation
- **Recommended Steam Tags** (ordered by discovery weight):
  1. `Cozy`
  2. `Relaxing`
  3. `Wholesome`
  4. `Simulation`
  5. `Cute`
  6. `Nature`
  7. `Robots`
  8. `3D`
  9. `Casual`
  10. `Singleplayer`
  11. `Sandbox`
  12. `Satisfying`
  13. `Atmospheric`
  14. `Controller`
  15. `Family Friendly`
- **Player Support**: Single-player
- **Controller Support**: Full Controller Support (Keyboard + Mouse + Gamepad)
- **Steam Features**:
  - Steam Achievements (18 achievements — API names `ACH_FIRST_CUT` through `ACH_NEXT_SEASON` in `scripts/steam_bridge.gd`)
  - Steam Cloud (optional — saves live in `overgrown_slot_1..3.json` + `settings.cfg`)
  - Full Controller Support
- **Supported Platforms**: Windows (`x86_64`), Linux / SteamOS (`x86_64`, native Vulkan Forward+)

---

## Steamworks Asset Checklist

Reproduce all capsules from 1080p captures with `python3 tools/build_store_assets.py` (outputs to `/home/juanix/Pictures/overgrown-store-art/`):

- [x] `header_capsule.png` — `920×430` (RGB PNG)
- [x] `small_capsule.png` — `462×174` (RGB PNG)
- [x] `main_capsule.png` — `1232×706` (RGB PNG)
- [x] `vertical_capsule.png` — `748×896` (RGB PNG)
- [x] `library_hero.png` — `3840×1240` (RGB PNG, key art only — no baked text)
- [x] `library_logo.png` — `1280×720` (RGBA transparent PNG)
- [x] 5× 1920×1080 store screenshots in `/home/juanix/Pictures/overgrown-v1-kit/` (`01_title_front_lawn.png` through `05_dock_shop_buddy_hats.png`)
- [x] Gameplay timelapse video (`overgrown_timelapse.webm`)
- [ ] Register 18 Steamworks Achievement API IDs (`ACH_*`) in Steamworks Partner portal matching `SteamBridge.ACHIEVEMENT_API_MAP`
- [ ] Upload Windows & Linux depots via `steamcmd` and verify Steam Deck 1280×800 launch
