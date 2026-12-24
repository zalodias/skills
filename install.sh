#!/usr/bin/env bash

# Symlinks every skill in this repo into ~/.agents/skills, and exposes the repo
# to Claude Code as the `zalodias` plugin (skills run as /zalodias:<skill>)

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIRS=(
  "$HOME/.agents/skills"
)
CLAUDE_DIR="$HOME/.claude/skills"
PLUGIN_NAME="zalodias"

for TARGET_DIR in "${TARGET_DIRS[@]}"; do
  mkdir -p "$TARGET_DIR"

  linked=0
  skipped=0
  refreshed=0
  removed=0

  printf '%s\n' "$TARGET_DIR"

  for skill_dir in "$REPO_DIR"/*/; do
    [ -f "$skill_dir/SKILL.md" ] || continue

    name="$(basename "$skill_dir")"
    src="${skill_dir%/}"
    dest="$TARGET_DIR/$name"

    if [ -L "$dest" ]; then
      current="$(readlink "$dest")"
      if [ "$current" = "$src" ]; then
        printf '  ok       %s\n' "$name"
        skipped=$((skipped + 1))
        continue
      fi
      rm "$dest"
      ln -s "$src" "$dest"
      printf '  refreshed %s (was -> %s)\n' "$name" "$current"
      refreshed=$((refreshed + 1))
    elif [ -e "$dest" ]; then
      printf '  skip      %s (exists and is not a symlink — leaving alone)\n' "$name" >&2
      continue
    else
      ln -s "$src" "$dest"
      printf '  linked    %s\n' "$name"
      linked=$((linked + 1))
    fi
  done

  # Remove dead links left behind by skills deleted from this repo
  for link in "$TARGET_DIR"/*; do
    [ -L "$link" ] && [ ! -e "$link" ] || continue
    case "$(readlink "$link")" in
      "$REPO_DIR"/*)
        rm "$link"
        printf '  removed   %s (no longer in this repo)\n' "$(basename "$link")"
        removed=$((removed + 1))
        ;;
    esac
  done

  printf 'Done. linked=%d refreshed=%d already-ok=%d removed=%d\n\n' \
    "$linked" "$refreshed" "$skipped" "$removed"
done

mkdir -p "$CLAUDE_DIR"
printf '%s\n' "$CLAUDE_DIR"

# Remove per-skill links into this repo; they would load without the namespace
for link in "$CLAUDE_DIR"/*; do
  [ -L "$link" ] || continue
  case "$(readlink "$link")" in
    "$REPO_DIR"/*)
      rm "$link"
      printf '  unlinked  %s\n' "$(basename "$link")"
      ;;
  esac
done

# The plugin folder must be a real directory: Claude Code finds no skills when
# the folder itself is a symlink to this repo
plugin_dir="$CLAUDE_DIR/$PLUGIN_NAME"
if [ -L "$plugin_dir" ]; then
  rm "$plugin_dir"
fi
mkdir -p "$plugin_dir/.claude-plugin"
ln -sfn "$REPO_DIR/.claude-plugin/plugin.json" "$plugin_dir/.claude-plugin/plugin.json"
ln -sfn "$REPO_DIR" "$plugin_dir/skills"
printf '  linked    %s (plugin)\n' "$PLUGIN_NAME"
