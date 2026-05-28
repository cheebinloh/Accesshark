#!/usr/bin/env bash
# sync_android.sh
# Copies config/ and html/ into the Android assets directory.
# Usage: ./sync_android.sh [android-project-dir]

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ANDROID_DIR="${1:-$SCRIPT_DIR/android}"

SRC_CONFIG="$SCRIPT_DIR/config"
SRC_HTML="$SCRIPT_DIR/html"
DEST_CONFIG="$ANDROID_DIR/app/src/main/assets/config"
DEST_HTML="$ANDROID_DIR/app/src/main/assets/html"

echo "Syncing config/ -> Android assets/config/"
mkdir -p "$DEST_CONFIG"
rsync -av --delete "$SRC_CONFIG/" "$DEST_CONFIG/"

echo "Syncing html/   -> Android assets/html/"
mkdir -p "$DEST_HTML"
rsync -av --delete "$SRC_HTML/" "$DEST_HTML/"

echo "Android sync complete."
