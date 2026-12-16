#!/usr/bin/env bash
# Link every skill in skills/ into a Claude Code profile, so editing the repo
# updates the installed skill immediately.
#
#   ./install.sh                  link into ~/.claude-zed/skills (personal / Zed profile)
#   ./install.sh <config dir>     link into <config dir>/skills instead
#
# An existing skill folder that isn't already our link is moved aside to
# <config dir>/skills-backup-<date>/, never deleted.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
config="${1:-$HOME/.claude-zed}"
target="$config/skills"
backup="$config/skills-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$target"

for skill in "$repo"/skills/*/; do
  name="$(basename "$skill")"
  dest="$target/$name"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "${skill%/}" ]; then
    echo "ok       $name"
    continue
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    mkdir -p "$backup"
    mv "$dest" "$backup/$name"
    echo "backed up existing $name to $backup/"
  fi
  ln -s "${skill%/}" "$dest"
  echo "linked   $name -> ${skill%/}"
done
