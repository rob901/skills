# claude-skills

Personal Claude Code skills (GitHub `rob901/skills`), symlinked into the personal profile by `./install.sh`. See README.md.

## Setup facts

- **Two Claude profiles, kept separate on purpose.** Zed / Zed Tabs runs Claude with `CLAUDE_CONFIG_DIR=~/.claude-zed` (personal account). VS Code uses `~/.claude` (work account). `./install.sh` links the skills into `~/.claude-zed`. `./install.sh --work` puts separate **copies** of every skill into `~/.claude/skills`, plus `profile/work/CLAUDE.md` as `~/.claude/CLAUDE.md` (no hooks). `.githooks/post-commit` and `post-merge` rerun it after every commit and pull, so the work copies stay current; this clone has `core.hooksPath .githooks` set. The work profile's `settings.json` sets `SECURITY_CHECK_EMAIL_SUFFIX` to the work email domain so security-check accepts work commits; keep that domain out of this repo.
- **The repo is the source of truth.** `~/.claude-zed/skills/<name>` are symlinks to `skills/<name>` here. Edit here, never the installed copy.
- **Session-wide rules** live in `profile/CLAUDE.md`, linked as `~/.claude-zed/CLAUDE.md`, so they load at the start of every session in every project. Rules the user wants applied everywhere go there.
- **Zed Tabs** is the user's IDE: a custom Zed build from `~/projects/zed-ide` (GitHub `rob901/zed-ide`), built with `script/build-zed-tabs.sh`.
  - Test changes with `--test`, which installs a side-by-side "Zed Tabs Test.app" with its own data dir.
  - To ship a build, use `ZED_TABS_INSTALL_DIR=~/Downloads ... --no-build`; the user swaps it in by hand.
  - Claude runs inside Zed Tabs, so quitting it ends the session.
- **Zed Tabs link used by spinoff:** `zedtabs://agent/session?agent=claude-acp&id=<session>&cwd=<dir>&title=<t>&prompt=<text>&parent=<session>`.
  - It opens an existing Claude session as a new thread in the window that has `cwd`'s project open.
  - `prompt` is pre-filled in the message box, never sent.
  - `parent` puts the new thread's sidebar row directly under the parent thread's row, saved as part of the user's manual row order. Other new rows still appear at the top.
  - The test app uses `zedtabs-test://`. spinoff.sh chooses the scheme from `__CFBundleIdentifier`.
- **Git identity:** commit as `rob901 <49006418+rob901@users.noreply.github.com>`, never the work email. This repo's local git config already sets it.

## How the user wants spinoff to work (agreed and built 2026-12-16)

- The **main thread** holds the overall idea and the TODO list. It gathers the context that side threads need.
- **Side threads** do the building, and answer questions on specific topics.
- The message in the main thread when a spinoff starts is far too long today. Keep it to a line or two.
- The **recap after collecting** a side thread should highlight what was changed. It should add follow-up items to the main thread's TODO list, and new TODO items go at the top.

## Working style

The commit rules and the numbered TODO list are in `profile/CLAUDE.md`, which applies to every session.
