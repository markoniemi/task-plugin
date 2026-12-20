# Use cases

How the pipeline runs, and where the human stands in it, for each of the three
deployments this plugin has. The rules themselves are in
`skills/task/SKILL.md` — this file describes *who reads what, from where, and
when*, which is what the configuration keys are chosen against.

A status is written by one actor and read by another, so each case is walked
from its readers.

The actors:

* **the agent** — `/task:task`, `/task:next-task`, or a `run-factory` pass from
  the `dark-factory` plugin. It reads the working tree it is standing in, and
  nothing else.
* **the human at a gate** — the only one who sets `draft` →
  `planning`/`planned`, `plan_review` → `planned`, `in_review` → `approved`, and
  `cancelled`.
* **a collaborator** — reads the remote and never runs the plugin. Exists only
  in case C.

## A. One human, one agent, no factory

`create_branch: true`, `create_pull_request: false`,
`commit_state_changes: false`.

1. The human sets `planned` in `Tasks.md`, in their editor, on `main`.
2. The agent takes it in a session the human is watching. It writes the code,
   and the branch's first commit carries the `in_progress` flip with it — that
   is what the key off buys.
3. The agent sets `in_review` on the branch. `main` still says `planned`.
4. The human reviews in that same session and that same working tree, standing
   on the branch, and sets `approved` there.
5. The agent squashes the branch into `main` — which brings the status with it —
   and sets `done`.

Nobody ever reads `main`'s stale copy, because there is one working tree, one
session, and the human is in it. State on the branch is correct here, and one
commit per task is the point of the configuration.

## B. Factory, local git

`create_pull_request: false`, `commit_state_changes: true`. The factory is a
second reader and the human is not watching.

1. A pass starts. `run-factory` requires a clean tree, then reads
   `docs/tasks/Tasks.md` and every task file **from the tree it is standing
   in**, which between passes is `main`. Whatever `main` says is what the
   factory believes.
2. The pass takes up to three tasks, each with its own branch, so two or three
   live branches at once is normal. Nothing but `main` is common to them.
3. On each branch the factory implements, runs its AI review, writes
   `## AI review` and `## How to review`, and sets `in_review`.
4. The pass ends and reports which task waits at which gate. The human arrives
   later — next morning, fresh session, no branch named to them — reads
   `Tasks.md` on `main` to find what is waiting, reviews
   `git diff main...task/<slug>`, and sets `approved`.
5. The next pass reads `main`, sees `approved`, merges, sets `done`.

State must be on `main` at every step here, and two independent facts force it:

* The clean-tree gate. `commit_state_changes: false` leaves a status flip
  uncommitted, which *is* a dirty tree, which stops the next pass before step 1.
  An unattended factory therefore requires the key on.
* Steps 4 and 5 both begin at `main` with no branch named to them. A status that
  lives only on a branch is one they cannot see without first enumerating
  branches to learn which ones to look inside.

Because the branch carries work only and never writes `Tasks.md` or a task file,
three concurrent branches never conflict over the backlog, and the merge in
step 5 has nothing to collide with there.

The cost: at step 3 the agent stands on the branch while the task file lives on
`main`, so bookkeeping is a switch to `main`, the edit, the commit, and a switch
back. That is the price of one register.

## C. Factory, GitHub pull requests

`create_pull_request: true`, `commit_state_changes: true`.

1. Steps 1 to 3 of case B, plus the push, the open request and the `pr:` line.
2. The human reviews on GitHub, in a browser, possibly with no clone at all, and
   approves the request there.
3. **The human merges the request.** That is the whole of their part: they never
   open the task file, and they write `approved` nowhere.
4. The next pass reads the host for the task at `in_review`, finds the request
   merged, deletes the local branch and sets `done` on `main`. A request the
   human rejected instead reads `CHANGES_REQUESTED`, and the pass sets
   `changes_requested`, which is already the agent's to fix. One `gh pr view`
   answers both.
5. An approved request nobody has merged is where the pass stops: it reports that
   merging is the human's and leaves the task at `in_review`, every pass, for as
   long as it takes.

Three things this case shows that the local one hides:

* The request's diff contains no task file, so `## How to review` is not in the
  request. It is on `main`, at a stable path, readable in the browser without a
  checkout — but a reviewer looks in the request first, so it has to be said.
* The human's gate is on the host and the protocol's gate is in the file, so one
  of them has to derive from the other. Deriving `approved` would mean an agent
  setting the one status reserved for a human, so the merge is read instead: it
  is the human's own action, it means nobody rejected the work, and it lands the
  task at `done` without `approved` ever being written. With requests on,
  `approved` is a status the pipeline never occupies.
* A collaborator who is not the factory's human reads remote `main` to see what
  is in flight. Only the brackets on `main` serve them at all.

## What picks between them

`commit_state_changes` does, and it decides two things at once: whether a status
change is a commit of its own, and where the task file and its brackets live.
Case A is the key off — no second reader, state with the work. Cases B and C are
the key on — a second reader, state on `main`. `skills/task/references/branches.md`
states the rule in **Where the state lives with a branch**; this file holds the reason.
