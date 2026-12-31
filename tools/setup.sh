#!/bin/sh
# Downloads the CC0 assets (about 300 MB), thins the tree, imports the project.
set -e
cd "$(dirname "$0")/.."
# A linked worktree starts from the main checkout's assets and import cache. Existing files are kept.
main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")
if [ ! -d .godot ] && [ "$main" != "$PWD" ] && [ -d "$main/.godot/imported" ]; then
	for kind in hdri textures models; do cp -Rn "$main/assets/$kind" assets/ || true; done
	cp -R "$main/.godot" .
fi
python3 tools/fetch_assets.py
[ -f assets/models/tree/tree.glb ] || { mkdir -p assets/models/tree; blender -b --factory-startup -P tools/build_tree.py; }
godot --headless --path . --import
