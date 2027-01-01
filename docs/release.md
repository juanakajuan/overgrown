# Overgrown Release Guide (itch.io & Steam)

This guide covers building verified desktop archives, capturing store media, publishing to itch.io and Steam, and verifying the build on Steam Deck.

## 1. Pre-Release Checklist

1. Seed assets and confirm the toolchain:
   ```sh
   sh tools/setup.sh
   .agents/skills/verify/scripts/verify-overgrown.sh doctor
   ```
2. Run the full automated verification suite:
   ```sh
   .agents/skills/verify/scripts/verify-overgrown.sh check --run-id release-check
   .agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode standalone --run-id release-prev-sa
   .agents/skills/verify/scripts/verify-overgrown.sh preview-check --mode inplace --run-id release-prev-f3
   ```
   Clean up scratch directories afterward (`verify-overgrown.sh cleanup --run-id <id>`).
3. Update `application/file_version` and `application/product_version` in `export_presets.cfg` when cutting a new version tag.
4. Generate fresh 1920x1080 store screenshots (all 4 lawns + Dock Shop & Buddy Hats) and the looping gameplay clip:
   ```sh
   tools/capture_store_kit.sh
   ```
   Outputs land in `/home/juanix/Pictures/overgrown-v1-kit/` (override with `--out-dir DIR`).

## 2. Building Desktop Archives

`tools/export.sh` validates Godot 4.8+, export templates, `export_presets.cfg`, and the headless check suite before exporting self-contained binaries (`embed_pck=true`).

### Dry-run / preflight check

```sh
tools/export.sh all --check
```

### Install Godot 4.8 export templates (if missing)

Templates must live in `${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.8.stable/` with `linux_release.x86_64` and `windows_release_x86_64.exe`. Install them via:
- Godot Editor: **Editor -> Manage Export Templates -> Download and Install**, or
- Extract `Godot_v4.8-stable_export_templates.tpz` (`templates/*`) into the directory above.

### Build Linux & Windows release packages

```sh
tools/export.sh all --version v1.0.0
```

Outputs in `build/release/`:
- `overgrown-v1.0.0-linux-x86_64.tar.gz`
- `overgrown-v1.0.0-windows-x86_64.zip`
- `SHA256SUMS.txt`

## 3. Publishing to itch.io (`butler`)

1. Install [butler](https://itch.io/docs/butler/) and authenticate once:
   ```sh
   butler login
   ```
2. Push each platform to its own channel (replace `USER/overgrown` with your itch.io project slug):
   ```sh
   butler push build/release/overgrown-v1.0.0-linux-x86_64.tar.gz USER/overgrown:linux-64 --userversion 1.0.0
   butler push build/release/overgrown-v1.0.0-windows-x86_64.zip USER/overgrown:windows-64 --userversion 1.0.0
   ```
3. Verify channel status:
   ```sh
   butler status USER/overgrown
   ```
4. Upload the 5 store screenshots and looping clip from `/home/juanix/Pictures/overgrown-v1-kit/` on the itch.io edit page and mark the release public.

## 4. Publishing to Steam (`steamcmd`)

1. Stage extracted depot directories:
   ```sh
   mkdir -p build/steam/linux build/steam/windows
   cp build/linux/overgrown.x86_64 build/steam/linux/overgrown.x86_64
   cp build/windows/overgrown.exe build/steam/windows/overgrown.exe
   ```
2. Create depot and app VDF scripts (replace `APP_ID`, `LINUX_DEPOT_ID`, `WIN_DEPOT_ID` with your Steamworks IDs):

   `build/steam/depot_linux.vdf`:
   ```vdf
   "DepotBuildConfig"
   {
       "DepotID" "LINUX_DEPOT_ID"
       "ContentRoot" "./linux"
       "FileMapping"
       {
           "LocalPath" "*"
           "DepotPath" "."
           "recursive" "1"
       }
   }
   ```

   `build/steam/depot_windows.vdf`:
   ```vdf
   "DepotBuildConfig"
   {
       "DepotID" "WIN_DEPOT_ID"
       "ContentRoot" "./windows"
       "FileMapping"
       {
           "LocalPath" "*"
           "DepotPath" "."
           "recursive" "1"
       }
   }
   ```

   `build/steam/app_build.vdf`:
   ```vdf
   "AppBuild"
   {
       "AppID" "APP_ID"
       "Desc" "Overgrown v1.0.0"
       "BuildOutput" "./output"
       "ContentRoot" "."
       "SetLive" ""
       "Depots"
       {
           "LINUX_DEPOT_ID" "depot_linux.vdf"
           "WIN_DEPOT_ID" "depot_windows.vdf"
       }
   }
   ```
3. Upload the build with `steamcmd`:
   ```sh
   steamcmd +login YOUR_STEAM_ACCOUNT +run_app_build "$(pwd)/build/steam/app_build.vdf" +quit
   ```
4. In Steamworks Partner, test on a beta branch first, then set the build live on the `default` branch. Configure launch options for Linux (`overgrown.x86_64`) and Windows (`overgrown.exe`).

## 5. Steam Deck Verification Checklist

- [ ] **Native Linux launch**: Launches cleanly on SteamOS without requiring Proton (Vulkan Forward+).
- [ ] **1280x800 (16:10) display**: Title screen, HUD pills, Dock Shop tabs, Garden Journal, and Settings modal fit without clipping or unreadable text.
- [ ] **Gamepad-only flow**: Full playthrough from Title Screen -> Save Slots -> Mowing -> Dock Shop (`LB`/`RB` tabs) -> Journal (`X`) -> Grass Finder (`Y`) -> Settings (`B` / Start) -> Exit, with zero focus traps and controller button glyphs shown automatically.
- [ ] **Performance & thermals**: Holds 60 FPS (or locked 45/60 Hz) across Front Lawn, Orchard, Pond, and Greenhouse with buddies and rain active; check GPU frame time under default settings.
- [ ] **Crash-safe saves & Steam Cloud**: Save files live under `~/.local/share/godot/app_userdata/Overgrown/overgrown_slot_[1-3].json` (with `.json.bak` automatic recovery). Configure Steam Cloud Auto-Cloud for `overgrown_slot_*.json` and `settings.cfg`.
- [ ] **Sleep / resume**: Suspending and waking the Deck mid-trip preserves audio, input, and lawn state without stalling.
