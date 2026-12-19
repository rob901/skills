# claude-skills

Personal Claude Code skills, plus the rules loaded at the start of every session.

| Skill | What it does |
|---|---|
| [`spinoff`](skills/spinoff/SKILL.md) | Spins a tangent off into a side thread: a forked copy of the conversation that opens as its own chat (a new tab in VS Code or Zed Tabs) and hands back one written result. |
| [`conversation`](skills/conversation/SKILL.md) | Changes how Claude chats for the rest of a session: `brief`/`detailed`, `discuss`/`act`, `teach`, `walkthrough` (no code in messages; one line per changed file and why), `normal` to reset. |
| [`security-check`](skills/security-check/SKILL.md) | Before commit and push: scans the uncommitted changes for secrets, key files, personal details and the wrong git identity, reviews the changed code and config, and gives a go / no-go. `.` or a folder checks just that folder; `--all` checks every file, not just the changes. |

## Session rules

[`profile/CLAUDE.md`](profile/CLAUDE.md) is installed as the profile's `CLAUDE.md`, which Claude Code loads at the start of every session in every project. Add rules there that should always apply.

## Hooks

Scripts in [`profile/hooks/`](profile/hooks/) are linked into `<profile>/hooks/`. Claude Code runs them from hooks set in `<profile>/settings.json`, which stays a local file (Claude Code writes to it), so add the hook there by hand on a new machine.

- `security-check-gate.sh`: before any `git commit` or `git push` Claude runs, it scans that repo with the [`security-check`](skills/security-check/SKILL.md) scanner. Blocking findings stop the command; warnings are shown and the command goes ahead. Its `settings.json` entry:

  ```json
  {
    "hooks": {
      "PreToolUse": [
        {
          "matcher": "Bash",
          "hooks": [
            {
              "type": "command",
              "if": "Bash(*git*)",
              "command": "\"$HOME/.claude-zed/hooks/security-check-gate.sh\"",
              "timeout": 60,
              "statusMessage": "security-check before git commit/push"
            }
          ]
        }
      ]
    }
  }
  ```

## Install

```sh
./install.sh                    # links the skills, profile/CLAUDE.md and hooks into ~/.claude-zed (personal profile)
./install.sh <config dir>       # or links them into another profile
./install.sh --work             # copies the skills and profile/work/CLAUDE.md into ~/.claude (work profile)
```

Linked skills follow the repo, so edits here take effect in the next message that loads the skill; there is nothing to reinstall. The work profile gets separate copies instead. The git hooks in `.githooks/` refresh them after every commit and pull here; turn them on once per clone with `git config core.hooksPath .githooks`, or run `./install.sh --work` by hand. Copies it made are replaced without a backup. In the work profile, set `SECURITY_CHECK_EMAIL_SUFFIX` in `~/.claude/settings.json` (`"env"`) to the work email domain, so security-check accepts work commits. Anything already in the way is moved to `<profile>/skills-backup-<date>/`, never deleted.

## Notes

- `spinoff` opens side threads in Zed Tabs through `zedtabs://agent/session` links. These need the Zed Tabs build from the zed-ide fork; in plain Zed it falls back to printing a `claude --resume` command.
- `spinoff` honours `CLAUDE_CONFIG_DIR`, so it works in a profile other than `~/.claude`.
