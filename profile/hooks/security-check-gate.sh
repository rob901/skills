#!/bin/bash
# PreToolUse hook (Bash): before any `git commit` or `git push`, run the
# security-check scanner on the repo the command acts on.
#   BLOCK findings -> exit 2 (the command is stopped; findings go to Claude)
#   WARN only      -> allowed, warnings shown to the user
#   nothing        -> allowed silently
input=$(cat)
cmd=$(jq -r '.tool_input.command // ""' <<<"$input")
cwd=$(jq -r '.cwd // ""' <<<"$input")

# Only git commit / git push (also `git -C dir commit`).
grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(commit|push)([[:space:]]|$)' <<<"$cmd" || exit 0

# Which repo: `git -C <dir>`, else a leading `cd <dir> &&`, else the session cwd.
dir=$(sed -nE 's/.*git[[:space:]]+-C[[:space:]]+([^[:space:]]+).*/\1/p' <<<"$cmd" | head -1)
[ -z "$dir" ] && dir=$(sed -nE 's/^[[:space:]]*cd[[:space:]]+([^;&|[:space:]]+).*/\1/p' <<<"$cmd" | head -1)
dir=${dir//\"/}; dir=${dir//\'/}
dir=${dir/#\~/$HOME}
[ -z "$dir" ] && dir=$cwd
case $dir in /*) ;; *) dir="$cwd/$dir" ;; esac
repo=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

out=$(python3 -I "$HOME/.claude-zed/skills/security-check/scan.py" "$repo" 2>&1)
if grep -q '^BLOCK' <<<"$out"; then
  printf 'security-check blocked this git commit/push:\n%s\n' "$out" >&2
  exit 2
fi
if grep -q '^WARN' <<<"$out"; then
  jq -n --arg m "security-check warnings (commit/push allowed):
$out" '{systemMessage: $m}'
fi
exit 0
