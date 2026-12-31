#!/bin/sh
# Runs the game checks as fast as the CPU allows, in a throwaway save folder so parallel runs never share files.
cd "$(dirname "$0")/.."
XDG_DATA_HOME=$(mktemp -d)
export XDG_DATA_HOME
trap 'rm -rf "$XDG_DATA_HOME"' EXIT
godot --headless --audio-driver Dummy --path . --fixed-fps 60 -- --check
