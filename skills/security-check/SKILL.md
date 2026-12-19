---
name: security-check
description: Security-check a repo's uncommitted changes before commit and push, and give a short go / no-go. Looks for secrets, credentials, key files, personal details, the wrong git identity, and risky code or config. Use when the user runs /security-check, asks whether changes are safe to commit, push or deploy, or asks for a security check before committing. Pass a folder (or . for the current directory) to check just that folder, and --all to check every file instead of just the changes.
argument-hint: "[. | folder ...] [--all]"
---

Checks what the next commit would add, before it is committed. It changes nothing: no fixes, no commits, unless the user asks afterwards.

The built-in `/security-review` is not a substitute: it reviews committed changes against `origin` (empty when working uncommitted on `main`), skips secrets and docs on purpose, and starts several sub-agents. Step 3 below applies its code checks to the uncommitted diff instead.

## 1. Pick what to check

- **Paths given as arguments:** check each one. A repo's top folder means the whole repo; a folder inside a repo limits the check to that folder; a folder outside git has all its files checked.
- **`.`, or "this directory" / "the current directory":** the current working directory only (run `pwd` to be sure), even when it is a subfolder of a repo.
- **No argument:** every repo touched in this conversation that has uncommitted changes (`git status --porcelain` not empty); otherwise the current directory's whole repo.

Check each one separately.

## 2. Run the scan

```bash
python3 -I "${CLAUDE_SKILL_DIR}/scan.py" <folder> [--all]
```

Changes only by default; `--all` checks every file in the folder, committed or not. Outside git, every file is always checked.

It prints `BLOCK` and `WARN` lines and a `SUMMARY`. Secret values are masked; never print one in full in a reply, and never copy one into a file.

- **BLOCK** lines are near-certain problems: a real-looking key or token, a key or state file, an unencrypted Ansible vault, or commits that would carry an email other than the expected one (the GitHub noreply address, unless `SECURITY_CHECK_EMAIL_SUFFIX` sets another ending, as the work profile does).
- **WARN** lines need a judgement: literal passwords, email addresses, MAC addresses, large files, files tracked despite `.gitignore`.

Open each finding's line and decide whether it is real. A test fixture, an example file or a documented placeholder is not a problem; say so in a few words and move on. In zed-ide, upstream Zed code has many fake keys and test emails; only findings in changed lines matter there.

## 3. Review the changed code

Read the diff (`git diff HEAD`, plus untracked files that are not ignored). Skip docs. Report only issues you are confident are real and newly added:

- **Code:** command or SQL injection from outside input, path traversal, unsafe deserialization or `eval`, missing auth checks on server code, disabled TLS or certificate checks, secrets written to logs.
- **Infrastructure and config** (home-network especially): services exposed beyond the LAN or bound to `0.0.0.0` when they should not be, firewall or port-forward rules opened, default or empty passwords, `chmod 777` or world-readable secrets, broad `sudo` rules, `curl … | sh` from unpinned sources, containers run privileged.
- **Public repos** (home-network is public): personal details such as home address, real names, public IP, and anything that maps the network more precisely than the repo already does.

For a large code change in zed-ide, mention that the built-in `/security-review` can be run on its branch after committing and before the pull request is merged.

## 4. Give the verdict

Keep it short. One block per repo:

```markdown
**<repo>: NO-GO** (or **GO**, or **GO, with notes**)
- `path:line`: <problem>. Fix: <one line>.
```

- **NO-GO** if any real BLOCK finding or a confident step-3 issue remains.
- **GO, with notes** if only warnings the user should glance at.
- **GO** if nothing real was found; say what was checked in one line (for example "4 changed files, no secrets, identity ok").

Leave out false positives except for a count ("3 example values ignored"). If there is a fix to make, offer to make it; do not make it unasked.
