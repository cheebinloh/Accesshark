#!/usr/bin/env bash
# sync_ios.sh
# Copies config/ and html/ into the iOS Resources directory.
# Usage: ./sync_ios.sh [ios-project-dir]

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
IOS_DIR="${1:-$SCRIPT_DIR/ios}"

SRC_CONFIG="$SCRIPT_DIR/config"
SRC_HTML="$SCRIPT_DIR/html"
DEST_CONFIG="$IOS_DIR/GKJewels/Resources/config"
DEST_HTML="$IOS_DIR/GKJewels/Resources/html"

echo "Syncing config/ -> iOS Resources/config/"
mkdir -p "$DEST_CONFIG"
rsync -av --delete "$SRC_CONFIG/" "$DEST_CONFIG/"

echo "Syncing html/   -> iOS Resources/html/"
mkdir -p "$DEST_HTML"
rsync -av --delete "$SRC_HTML/" "$DEST_HTML/"

echo "iOS sync complete."
echo ""
echo "REMINDER: In Xcode, ensure Resources/config and Resources/html"
echo "          are added to the target's 'Copy Bundle Resources' build phase."
