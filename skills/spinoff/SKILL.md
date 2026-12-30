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
   bash "${CLAUDE_SKILL_DIR}/spinoff.sh" new "${CLAUDE_SESSION_ID}" <slug> <brief-file> [todo-number]
   ```

   Pass the TODO number when the idea is an item on this conversation's running TODO list, as numbered in the last list shown: `3`, or `3b` for a point under it. The thread is then named `side #3: <slug>`. For several points of one item, pass the item's number. Leave it out when the idea is not from the list, and keep the number out of the slug.

   It forks this session, records the notes file, and opens the fork: in VS Code as a new tab with the opening prompt filled in but not sent, in Zed Tabs as a new agent thread under this one via a `zedtabs://` link; otherwise it prints the command to give the user. The fork takes one model turn, so allow it a minute or two. It prints one line saying where the thread opened.
4. Reply with one line, such as "Spun off **<slug>**; `/spinoff collect` brings it back." If the script could not open the thread, give its command instead. Do not repeat the brief, the notes path or the session id. If this conversation keeps a running TODO list, add the side thread to it and show the list as usual. Then continue the main thread as if the tangent were parked. Do not work on the spun-off idea here.

## Wrap up (inside a side thread)

Replace the Result section of the notes file, written for a reader who saw none of this chat, in this shape:

```markdown
## Result

**Outcome:** <the decision or answer, in one or two sentences>

**Changed:**
- <file path, or system/device>: <what changed, in one line; say if it is uncommitted>
(or just "- Nothing changed.")

**Follow-ups for the main thread:**
- <one TODO item per line, most important first>
(or just "- None.")

**Details:** <reasons that matter, anything else the main thread needs, paths to files produced>
```

List every file, setting, service or device the side thread changed, including ones it changed and then reverted, if they are left in a different state. Set `status: done`. Tell the user it is ready to collect and this chat can be closed.

## Collect (main thread)

Run `bash "${CLAUDE_SKILL_DIR}/spinoff.sh" list "${CLAUDE_SESSION_ID}"`. For each thread that is `done` and not yet collected, read its notes file and recap it:

- **Headline:** the slug and its outcome in one line.
- **What changed:** each item from its Changed list, one line each, uncommitted ones marked. If nothing changed, say so in a few words.
- Only then any detail the user needs in order to act.

Add its follow-ups to the main thread's running TODO list, **at the top**, above existing items, and drop the item for the side thread itself (find it by topic: the list may have been renumbered since the `todo:` number in the notes was saved). Show the updated list at the end of the reply. Older results without a Changed or Follow-ups section: work out both from the text.

Then add `collected: <date>` under its `status` line so it is not reported twice. Mention threads still `open` by name only.
