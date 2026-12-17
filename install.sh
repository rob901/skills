#!/usr/bin/env bash
# Link every skill in skills/ and the profile-wide rules (profile/CLAUDE.md)
# into a Claude Code profile, so editing the repo updates them immediately.
#
#   ./install.sh                  link into ~/.claude-zed/skills (personal / Zed profile)
#   ./install.sh <config dir>     link into <config dir>/skills instead
#
# An existing skill folder or CLAUDE.md that isn't already our link is moved aside to
# <config dir>/skills-backup-<date>/, never deleted.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
config="${1:-$HOME/.claude-zed}"
target="$config/skills"
backup="$config/skills-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$target"


# Links $1 at $2, moving anything else already there into the backup folder.
link() {
  local src="$1" dest="$2" name
  name="$(basename "$dest")"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "ok       $name"
    return
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    mkdir -p "$backup"
    mv "$dest" "$backup/$name"
    echo "backed up existing $name to $backup/"
  fi
  ln -s "$src" "$dest"
  echo "linked   $name -> $src"
}

# Rules loaded at the start of every session in this profile.
link "$repo/profile/CLAUDE.md" "$config/CLAUDE.md"

for skill in "$repo"/skills/*/; do
  link "${skill%/}" "$target/$(basename "$skill")"
done
