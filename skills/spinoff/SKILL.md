---
name: spinoff
description: Spin a tangent off into a side thread - a separate chat that starts with this conversation's full history while this one carries on. Use when the user asks to spin off, fork, branch or park an idea in its own chat, or asks what came back from a side thread. Also offer it yourself, in one line, when a new idea comes up mid-thread that is a self-contained subset of the project and looks likely to take several turns away from the main work.
argument-hint: "<idea to spin off> | done | collect"
---

A side thread is a copy of this conversation that opens as its own chat. It remembers everything up to the fork, the main thread never sees what is said in it, and it hands back one written result. Its notes live in `.claude/side-threads/<slug>.md` in the folder this session was started in.

Pick the mode from the arguments and from where you are:

- `done`, or you are in a side thread (the history contains a `[Side thread: <slug>]` message) and the user is wrapping up: **Wrap up**.
- `collect`, or the user asks what came back: **Collect**.
- Anything else, in the main thread: **Start**.

## Offering one unprompted

Offer when a tangent has all three: it is separable from the current task, it needs discussion or work of its own (not a one-reply answer), and following it here would bury the main thread. Do not offer for quick questions, for the main task itself, or from inside a side thread.

Offer in a single closing line, such as "This could be a side thread - want me to spin it off?", then carry on with the main work. Offer once per idea; if the user ignores or declines it, drop it. Start one only after the user says yes.

## Start

1. Write a brief to a temporary file in the scratchpad or `$TMPDIR`. Line 1 is the question or goal in one sentence: it becomes the title and the opening prompt of the new chat, so phrase it as something the user would send. Below it, add two to five lines: what outcome is wanted, and any constraint the side thread must respect. Do not restate the conversation; the side thread already has it.
2. Pick a short kebab-case slug.
3. Run (from any directory; the script works out which folder this session belongs to):

   ```bash
   bash "${CLAUDE_SKILL_DIR}/spinoff.sh" new "${CLAUDE_SESSION_ID}" <slug> <brief-file>
   ```

   It forks this session, records the notes file, and opens the fork: in VS Code as a new tab with the opening prompt filled in but not sent, in Zed Tabs as a new agent thread via a `zedtabs://` link; otherwise it prints the command to give the user. The fork takes one model turn, so allow it a minute or two.
4. Tell the user in one or two lines: the side thread is open, where its result will land, and that `/spinoff collect` brings it back. Then continue the main thread as if the tangent were parked. Do not work on the spun-off idea here.

## Wrap up (inside a side thread)

Replace the Result section of the notes file with the outcome, written for a reader who saw none of this chat: the decision or answer, the reasons that matter, what the main thread should do next, and paths to anything produced. Set `status: done`. Tell the user it is ready to collect and this chat can be closed.

## Collect (main thread)

Run `bash "${CLAUDE_SKILL_DIR}/spinoff.sh" list "${CLAUDE_SESSION_ID}"`. Read each thread that is `done` and not yet collected, give the user its result in a few lines, and fold it into the main work. Then add `collected: <date>` under its `status` line so it is not reported twice. Mention threads still `open` by name only.
