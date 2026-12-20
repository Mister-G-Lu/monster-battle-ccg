#!/bin/sh
# Export release builds into dist/ (Windows Desktop and Linux x86_64).
# Usage: ./godot/tools/release/export_builds.sh [windows] [linux]
# Install matching Godot 4.7.x export templates first (Editor > Manage Export
# Templates). Set GODOT_BIN to override the editor binary.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
PROJECT="$ROOT/godot"
DIST="$ROOT/dist"

GODOT="${GODOT_BIN:-}"
if [ -z "$GODOT" ]; then
    for candidate in "$PROJECT"/tools/Godot*_console.exe "$PROJECT"/tools/Godot*_win64.exe; do
        if [ -x "$candidate" ]; then
            GODOT="$candidate"
            break
        fi
    done
fi
if [ -z "$GODOT" ]; then
    for candidate in godot4 godot; do
        if command -v "$candidate" >/dev/null 2>&1; then
            GODOT="$candidate"
            break
        fi
    done
fi
if [ -z "$GODOT" ]; then
    echo "export_builds: Godot 4.7.x not found. Set GODOT_BIN or add godot to PATH." >&2
    exit 1
fi

if [ "$#" -eq 0 ]; then
    set -- windows linux
fi
for target in "$@"; do
    case "$target" in
        windows|win)
            preset="Windows Desktop"
            out="$DIST/windows/MonsterBattleCCG.exe"
            ;;
        linux)
            preset="Linux"
            out="$DIST/linux/MonsterBattleCCG.x86_64"
            ;;
        *)
            echo "Usage: $0 [windows] [linux]" >&2
            exit 2
            ;;
    esac
    mkdir -p "$(dirname -- "$out")"
    echo "Exporting $preset -> ${out#"$ROOT"/}"
    "$GODOT" --headless --path "$PROJECT" --export-release "$preset" "$out"
    if [ "$target" = "linux" ]; then
        chmod +x "$out" 2>/dev/null || true
    fi
done
