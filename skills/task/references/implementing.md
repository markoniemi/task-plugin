# Implementing, and reaching review

The three transitions the agent owns on the way from an accepted plan to a
review: `planned` → `in_progress`, `in_progress` → `in_review`, and
`changes_requested` → `in_review`. The index in `skills/task/SKILL.md` sends you
here.

**`planned` → `in_progress`** — set `in_progress`, and commit it on `main` when
`commit_state_changes` is on; with that key off the change waits for the first
commit that has content (see **Configuration** and **Where the state lives**).
`planned` is only ever set by a human — from `plan_review` once they accepted the
plan, or straight from `draft` with no `# Implementation Plan` section, which
waives planning — so it means cleared to implement. Implement it, and never go
back and write a plan for a task a human set to `planned` without one. A human who
rejects a plan does it at `plan_review`, by setting `planning` again or `draft`;
`planned` with the plan section deleted reads as a waiver instead.

Write the code, the **unit tests** and the documentation the change makes wrong.
With `create_branch` on, that work goes on the task's branch, made when there is
something to commit (see **Lazy branches**). With `create_branch` off, leave
`branch:` out of the task file's frontmatter and commit everything on `main`. No
later step audits the documentation.

**`in_progress` → `in_review`** — the implementation is committed and ready to be
read. With `create_pull_request` off, nothing is pushed and nothing is opened: set
`in_review`, and the human reads the branch, or the commits on `main` when there
is no branch. With `create_pull_request` on, push the branch, open the request as
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/pull-request.md` describes — read
that file now — add its URL to the task file as a `pr:` line under the
frontmatter, and set `in_review`. That file resolves the host from
`pull_request_url` or from `origin`, and refuses a host it cannot drive: when it
does, the work stays committed and the task **stays at `in_progress`**, with the
host named for the human to open the request there by hand.

With a branch, first bring it up to date with `origin/<main_branch>`. If the remote
has moved since the branch was cut — `git merge-base --is-ancestor origin/<main_branch> <branch>`
fails — run `git merge origin/<main_branch>` on the branch: a merge, never a rebase, since history is not
rewritten. Its first line in `## How to review` records the outcome,
`base: main moved, merged <sha>` or `base: up to date`. With no branch there is
nothing to merge. A conflict stops the step: `git merge --abort`, leave the task at
`in_progress`, and name the conflicting files.

With `create_pull_request` on, `in_review` is set only when every check is green.
A check still red when the driver stops leaves the task at `in_progress`, and the
task file records `checks failing: <names>`. A driver that gives up for good may
set `in_review` with checks red, but only with that record, so the human sees it
at the gate. How many fix rounds a driver tries is not this protocol's to count.

Either way, append a `## How to review` section to the task file first — on `main`
with `commit_state_changes` on, so write it there and leave the branch alone (see
**Where the state lives**). A handful of steps in whatever shape fits: the screen
and what to look at, the command and the output to expect, or what to read and the
command that proves it. Write steps you have run; one you have not run, a
click-through you could not perform, says so. Do not restate the plan or the
`## Result`.

**`changes_requested` → `in_review`** — fix what the review asked for where the work
lives, the task branch or `main`, and commit. Then set `in_review` where the state
lives, which with `commit_state_changes` on is `main`
(see **Where the state lives**). An open request picks the new commits up when
the branch is pushed.

With requests on, a task whose request is open reads that request's comments before
it fixes anything, both at `in_review` and at `changes_requested` — the list and the
replies are in `skills/task/references/pull-request.md`, **Comments on an open
request**. Act on each comment or decline it with a reason, commit the changes to the
branch, reply on the host to every comment, and record each one under `## Comments` on
`main`. A pass that finds no new comments changes nothing.
