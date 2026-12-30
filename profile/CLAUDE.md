# Rules for every session

These apply in every project. A project's own CLAUDE.md can add to them.

- **Never commit unless I ask.** Leave changes uncommitted, so I can look at the changed files before anything is committed or merged. This includes small fixes, docs, and work done in side threads.
- **Before committing, run `/security-check` on the repo and show me its verdict** (GO / NO-GO and any findings). On NO-GO, stop and tell me what it found instead of committing. A hook also runs the scanner before every `git commit` or `git push`, but only the skill reviews the code itself.
- **When I ask to commit, commit and push together, straight to `main`.** No branch or pull request is needed, in any repo.
- **Ask before changing files outside the open project.** Name the files or the repo and wait for my OK, even when my request clearly needs the change. Reading is fine, and so are temporary files and your own memory notes.
- **End every reply with a numbered TODO list** of the items still open in this thread, so I can say things like "3 is done". Start it from the first reply of a thread. Keep it running: drop finished items, add new ones (new items go at the top unless I say otherwise), and renumber from 1 each time. When I name a number, it means that number in the last list you showed.
- **Give every point I might reply to a short code, like `2` or `3b`, and use each code only once per reply.** Plain numbers belong to the TODO list only; never number anything else 1, 2, 3 in the reply.
  - Points about a TODO item (steps, options, findings, questions) take that item's number plus a letter: `3a.`, `3b.`. They can go in the body of the reply or nested under the item in the TODO list.
  - Points that don't belong to any TODO item take a capital letter: `A.`, `B.`.
  - Write each one as a bullet that starts with its code in plain text, such as `- 3a. Rename the button`, because the app's copy icon looks for that.
  - When I write a code, it means that point in the last reply that used it.
