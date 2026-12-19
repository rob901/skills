#!/usr/bin/env bash
# Install the skills and session rules into a Claude Code profile.
#
#   ./install.sh                  personal (Zed) profile, ~/.claude-zed: links
#   ./install.sh <config dir>     link into another profile instead
#   ./install.sh --work           work (VS Code) profile, ~/.claude: copies
#
# Linked installs follow the repo: editing a skill here changes it at once.
# They get profile/CLAUDE.md as the profile's CLAUDE.md, the hook scripts in
# profile/hooks/, and every skill in skills/.
#
# The work install copies instead, so the work profile has its own separate
# files that edits here do not touch until ./install.sh --work runs again.
# The git hooks in .githooks/ run it after every commit and pull here
# (enable once per clone with: git config core.hooksPath .githooks).
# It gets profile/work/CLAUDE.md and every skill, but no hooks.
#
# Anything already in the way that differs is moved aside to
# <config dir>/skills-backup-<date>/, never deleted.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
mode=link
if [ "${1:-}" = "--work" ]; then
  mode=copy
  config="$HOME/.claude"
else
  config="${1:-$HOME/.claude-zed}"
fi
target="$config/skills"
backup="$config/skills-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$target"

# Moves whatever is at $1 into the backup folder.
back_up() {
  mkdir -p "$backup"
  mv "$1" "$backup/$(basename "$1")"
  echo "backed up existing $(basename "$1") to $backup/"
}

# Links $1 at $2.
link() {
  local src="$1" dest="$2" name
  name="$(basename "$dest")"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    echo "ok       $name"
    return
  fi
  if [ -e "$dest" ] || [ -L "$dest" ]; then back_up "$dest"; fi
  ln -s "$src" "$dest"
  echo "linked   $name -> $src"
}

# Copies $1 (file or folder) to $2, replacing an older copy. Folders copied
# here get a marker file, so a later run replaces them without a backup;
# anything else in the way is backed up first.
marker=".installed-by-claude-skills"
mark() { echo "Copy of $1, made by install.sh --work; replaced on the next run." > "$2/$marker"; }
copy() {
  local src="$1" dest="$2" name
  name="$(basename "$dest")"
  if [ ! -L "$dest" ] && [ -e "$dest" ] && diff -rq -x "$marker" "$src" "$dest" >/dev/null 2>&1; then
    [ -d "$dest" ] && [ ! -e "$dest/$marker" ] && mark "$src" "$dest"
    echo "ok       $name"
    return
  fi
  if [ -d "$dest" ] && [ ! -L "$dest" ] && [ -e "$dest/$marker" ]; then
    rm -rf "$dest"
  elif [ -e "$dest" ] || [ -L "$dest" ]; then
    back_up "$dest"
  fi
  cp -R "$src" "$dest"
  if [ -d "$dest" ]; then mark "$src" "$dest"; fi
  echo "copied   $name"
}

if [ "$mode" = link ]; then
  # Rules loaded at the start of every session in this profile.
  link "$repo/profile/CLAUDE.md" "$config/CLAUDE.md"

  # Hook scripts, run by the hooks set in <config dir>/settings.json (see README).
  mkdir -p "$config/hooks"
  for hook in "$repo"/profile/hooks/*; do
    link "$hook" "$config/hooks/$(basename "$hook")"
  done
else
  copy "$repo/profile/work/CLAUDE.md" "$config/CLAUDE.md"
fi

for skill in "$repo"/skills/*/; do
  "$mode" "${skill%/}" "$target/$(basename "$skill")"
done
