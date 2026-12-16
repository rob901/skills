# claude-skills

Personal Claude Code skills.

| Skill | What it does |
|---|---|
| [`spinoff`](skills/spinoff/SKILL.md) | Spins a tangent off into a side thread: a forked copy of the conversation that opens as its own chat (a new tab in VS Code or Zed Tabs) and hands back one written result. |
| [`conversation`](skills/conversation/SKILL.md) | Changes how Claude chats for the rest of a session: `brief`/`detailed`, `discuss`/`act`, `teach`, `walkthrough` (no code in messages; one line per changed file and why), `normal` to reset. |

## Install

```sh
./install.sh                    # links each skill into ~/.claude-zed/skills (personal profile)
./install.sh ~/.claude          # or into another profile
```

Skills are symlinked, so edits here take effect in the next message that loads the skill; there is nothing to reinstall. Existing skill folders with the same name are moved to `<profile>/skills-backup-<date>/`, never deleted.

## Notes

- `spinoff` opens side threads in Zed Tabs through `zedtabs://agent/session` links. These need the Zed Tabs build from the zed-ide fork; in plain Zed it falls back to printing a `claude --resume` command.
- `spinoff` honours `CLAUDE_CONFIG_DIR`, so it works in a profile other than `~/.claude`.
