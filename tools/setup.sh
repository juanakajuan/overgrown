#!/bin/sh
# Downloads the CC0 assets (about 300 MB), thins the tree, imports the project.
set -e
cd "$(dirname "$0")/.."
python3 tools/fetch_assets.py
[ -f assets/models/tree/tree.glb ] || { mkdir -p assets/models/tree; blender -b --factory-startup -P tools/build_tree.py; }
godot --headless --path . --import
