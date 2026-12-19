# Rules for every session

These apply in every project. A project's own CLAUDE.md can add to them.

- **Never commit unless I ask.** Leave changes uncommitted, so I can look at the changed files before anything is committed or merged. This includes small fixes, docs, and work done in side threads.
- **Before committing, run `/security-check` on the repo and show me its verdict** (GO / NO-GO and any findings). On NO-GO, stop and tell me what it found instead of committing. A hook also runs the scanner before every `git commit` or `git push`, but only the skill reviews the code itself.
- **When I ask to commit, commit and push together, straight to `main`.** No branch is needed. The exception is zed-ide (`~/projects/zed-ide`): there, commit to a new branch, push it, and give me the link to open the pull request; I merge it myself.
- **End every reply with a numbered TODO list** of the items still open in this thread, so I can say things like "3 is done". Start it from the first reply of a thread. Keep it running: drop finished items, add new ones (new items go at the top unless I say otherwise), and renumber from 1 each time. When I name a number, it means that number in the last list you showed.
