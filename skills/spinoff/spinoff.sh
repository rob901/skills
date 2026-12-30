#!/usr/bin/env bash
# spinoff.sh - side threads for a Claude Code conversation.
#   spinoff.sh new <parent-session-id> <slug> <brief-file> [todo-number]
#                                                             fork the session, open it
#   spinoff.sh list [session-id]                              show side threads + status
set -euo pipefail

# The folder a session belongs to is the one it was started in, which is not
# always the shell's current directory (Claude may have cd'd into a subfolder).
# A fork saved under any other folder cannot be opened by the editor.
session_root() {
  python3 -I - "$1" <<'PY'
import glob, json, os, re, sys
hits = glob.glob(os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "projects/*/%s.jsonl" % sys.argv[1]))
if not hits:
    sys.exit(1)
want = os.path.basename(os.path.dirname(hits[0]))
first = None
for line in open(hits[0], errors="replace"):
    try:
        cwd = json.loads(line).get("cwd")
    except Exception:
        continue
    if not cwd:
        continue
    first = first or cwd
    if re.sub(r"[^A-Za-z0-9]", "-", cwd) == want:
        print(cwd)
        sys.exit(0)
if first:
    print(first)
else:
    sys.exit(1)
PY
}

DIR=".claude/side-threads"

# Prints the link scheme of the Zed Tabs app this session runs in, if any.
zed_tabs_scheme() {
  [ -n "${SPINOFF_ZED_SCHEME:-}" ] && { echo "$SPINOFF_ZED_SCHEME"; return 0; }
  case "${__CFBundleIdentifier:-}" in
    dev.zed.Zed-Dev) echo zedtabs ;;
    dev.zed.Zed-Tabs-Test) echo zedtabs-test ;;
    *) return 1 ;;
  esac
}

# Brings the VS Code window that has folder $1 open to the front. Fails, doing
# nothing, unless a window is registered with exactly that folder (the extension
# writes one lock file per window) and the `code` command can be found.
vscode_focus_window() {
  python3 -I - "$1" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" <<'PY' || return 1
import glob, json, os, sys
want = os.path.realpath(sys.argv[1])
for f in glob.glob(os.path.join(sys.argv[2], "ide", "*.lock")):
    try:
        folders = json.load(open(f)).get("workspaceFolders", [])
    except Exception:
        continue
    if any(os.path.realpath(x) == want for x in folders):
        sys.exit(0)
sys.exit(1)
PY
  local code_bin
  code_bin=$(command -v code 2>/dev/null) || code_bin="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
  [ -x "$code_bin" ] || return 1
  "$code_bin" "$1" >/dev/null 2>&1
}

urlencode() { python3 -I -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$1"; }

cmd="${1:-list}"

if [ "$cmd" = "list" ]; then
  sid="${2:-${CLAUDE_CODE_SESSION_ID:-}}"
  case "$sid" in *CLAUDE_SESSION_ID*) sid="${CLAUDE_CODE_SESSION_ID:-}";; esac
  if [ -n "$sid" ] && root=$(session_root "$sid") && [ -d "$root" ]; then cd "$root"; fi
  shopt -s nullglob
  files=("$DIR"/*.md)
  [ ${#files[@]} -eq 0 ] && { echo "No side threads in $PWD/$DIR"; exit 0; }
  for f in "${files[@]}"; do
    status=$(sed -n 's/^status: *//p' "$f" | head -1)
    collected=$(sed -n 's/^collected: *//p' "$f" | head -1)
    title=$(sed -n 's/^title: *//p' "$f" | head -1)
    echo "[$status${collected:+, collected $collected}] $PWD/$f - $title"
  done
  exit 0
fi

[ "$cmd" = "new" ] || { echo "usage: spinoff.sh new <parent-session-id> <slug> <brief-file> [todo-number] | list" >&2; exit 2; }

parent="${2:-}"; slug="${3:-}"; brief_file="${4:-}"; todo="${5:-}"; todo="${todo#\#}"
case "$parent" in ""|*CLAUDE_SESSION_ID*) parent="${CLAUDE_CODE_SESSION_ID:-}";; esac
[ -n "$parent" ] || { echo "No parent session id" >&2; exit 2; }
[[ "$slug" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { echo "slug must be kebab-case" >&2; exit 2; }
[ -z "$todo" ] || [[ "$todo" =~ ^[0-9]+[a-z]?$ ]] || { echo "todo number must look like 3 or 3b" >&2; exit 2; }
name="side${todo:+ #$todo}: $slug"
[ -f "$brief_file" ] || { echo "brief file not found: $brief_file" >&2; exit 2; }

if root=$(session_root "$parent") && [ -d "$root" ]; then
  cd "$root"
else
  echo "Warning: could not find the folder session $parent belongs to; using $PWD" >&2
fi

mkdir -p "$DIR"
# Keep side-thread notes out of git without touching tracked files.
if gitdir=$(git rev-parse --git-dir 2>/dev/null); then
  mkdir -p "$gitdir/info"
  grep -qxF "$DIR/" "$gitdir/info/exclude" 2>/dev/null || echo "$DIR/" >> "$gitdir/info/exclude"
fi

file="$DIR/$slug.md"
[ -e "$file" ] && { echo "A side thread named '$slug' already exists: $file" >&2; exit 1; }
abs="$PWD/$file"
title=$(head -1 "$brief_file")
new=$(uuidgen | tr 'A-Z' 'a-z')

{
  echo "---"
  echo "title: $title"
  [ -z "$todo" ] || echo "todo: $todo"
  echo "status: open"
  echo "started: $(date '+%Y-%m-%d %H:%M')"
  echo "parent-session: $parent"
  echo "side-session: $new"
  echo "---"
  echo
  echo "## Brief"
  echo
  cat "$brief_file"
  echo
  echo "## Result"
  echo
  echo "_Not written yet._"
} > "$file"

kick="[Side thread: $slug] This conversation is now a spin-off copy of the main thread. The main thread carries on separately and cannot see anything said here.

Topic of this side thread:
$(cat "$brief_file")

Rules for this side thread:
- Stay on this topic. If the user drifts back to main-thread work, remind them once that this is the side thread.
- Keep it short; the aim is one decision or one output, then wrap up.
- When the topic is settled or the user says to wrap up, replace the Result section of $abs as below, written for the main thread to read cold, and change 'status: open' to 'status: done'. Then tell the user it is ready for the main thread to collect.

## Result

**Outcome:** <the decision or answer, in one or two sentences>

**Changed:**
- <file path, or system/device>: <what changed, in one line; say if it is uncommitted>
(or just: - Nothing changed.)

**Follow-ups for the main thread:**
- <one TODO item per line, most important first>
(or just: - None.)

**Details:** <reasons that matter, anything else the main thread needs, paths to files produced>

Reply now with one short line confirming the topic. Do not use any tools in this reply."

# Prefer the binary running this session; a different `claude` on PATH may be older.
CLAUDE_BIN="${CLAUDE_CODE_EXECPATH:-claude}"
[ -x "$CLAUDE_BIN" ] || CLAUDE_BIN=claude
# The editor opens the fork in the permission mode its last turn ran in, so run
# the kickoff turn in auto mode (SPINOFF_PERMISSION_MODE overrides).
if ! "$CLAUDE_BIN" -p --resume "$parent" --fork-session --session-id "$new" --name "$name" \
    --permission-mode "${SPINOFF_PERMISSION_MODE:-auto}" "$kick" > "$DIR/.$slug.kickoff.log" 2>&1; then
  echo "Fork failed; see $PWD/$DIR/.$slug.kickoff.log" >&2
  rm -f "$file"
  exit 1
fi
rm -f "$DIR/.$slug.kickoff.log"

# A fork keeps references to the parent's subagent transcripts but not the
# files, so loading it warns that subagent history could not be restored.
parent_file=$(ls "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects/*/"$parent.jsonl" 2>/dev/null | head -1)
if [ -n "$parent_file" ] && [ -d "${parent_file%.jsonl}/subagents" ]; then
  mkdir -p "$(dirname "$parent_file")/$new"
  cp -R "${parent_file%.jsonl}/subagents" "$(dirname "$parent_file")/$new/" \
    || echo "Warning: could not copy subagent history to the side thread" >&2
fi

# Print one line: where the side thread opened, or how to open it.
if [ -n "${SPINOFF_NO_OPEN:-}" ]; then
  echo "Side thread $slug created ($new) but not opened (SPINOFF_NO_OPEN set)."
elif [ "${CLAUDE_CODE_ENTRYPOINT:-}" = "claude-vscode" ] || [ "${TERM_PROGRAM:-}" = "vscode" ]; then
  # A vscode:// link carries no window: VS Code hands it to whichever window was
  # focused last, and the fork above takes a minute or two, long enough for the user
  # to have clicked into another window. So bring this session's window forward
  # first. `code <folder>` focuses the window that already has the folder open; it
  # is only run when a window is known to have exactly this folder open, because
  # for any other folder it would open a new window.
  where="a new VS Code tab"
  if vscode_focus_window "$PWD"; then
    sleep "${SPINOFF_FOCUS_DELAY:-1.5}"
    where="a new tab in this session's VS Code window"
  else
    echo "Note: could not bring this session's VS Code window forward; the tab opens in the window used last." >&2
  fi
  open "vscode://anthropic.claude-code/open?session=$new&prompt=$(urlencode "$title")" \
    && echo "Side thread $slug opened in $where."
elif zed_scheme=$(zed_tabs_scheme); then
  # Zed Tabs (custom Zed build) opens an existing Claude session as a new thread.
  url="$zed_scheme://agent/session?agent=${SPINOFF_ZED_AGENT:-claude-acp}&id=$new&cwd=$(urlencode "$PWD")&title=$(urlencode "$name")&prompt=$(urlencode "$title")&parent=$parent"
  if open "$url"; then
    echo "Side thread $slug opened in Zed Tabs."
  else
    echo "Side thread $slug created, but Zed Tabs did not open it; resume with: CLAUDE_CONFIG_DIR=${CLAUDE_CONFIG_DIR:-$HOME/.claude} claude --resume $new"
  fi
elif [ "$(uname)" = "Darwin" ] && [ -n "${SPINOFF_TERMINAL:-}" ]; then
  # No editor link for this host (e.g. Zed): open a Terminal window resuming the fork.
  bin=$(command -v claude || echo "$CLAUDE_BIN")
  run="cd $(printf %q "$PWD") && CLAUDE_CONFIG_DIR=$(printf %q "${CLAUDE_CONFIG_DIR:-$HOME/.claude}") $(printf %q "$bin") --resume $new"
  osascript - "$run" >/dev/null <<'OSA' && echo "Side thread $slug opened in a new Terminal window." || echo "Side thread $slug created; open it with: $run"
on run argv
  tell application "Terminal"
    activate
    do script (item 1 of argv)
  end tell
end run
OSA
else
  if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
    echo "Side thread $slug created; open it in another terminal with: CLAUDE_CONFIG_DIR=$CLAUDE_CONFIG_DIR claude --resume $new"
  else
    echo "Side thread $slug created; open it in another terminal with: claude --resume $new"
  fi
fi
