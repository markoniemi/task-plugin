---
id: status-skill
status: plan_review
priority: high
kind: task
branch: task/status-skill
---

- add status skill, which prints status of current tasks

# Implementation Plan

## What it is

A fifth skill, read-only: it reads `docs/tasks/` and prints what each open task's
status is and who the next move belongs to. It changes no file and runs no git
command that writes.

It is the only skill that answers "where is everything" without picking anything
up, which is what makes it worth having: `next-task` picks, `task` advances,
`clean-tasks` deletes.

## Two overlaps to settle first

Neither is a blocker, but both decide how much of this is new code.

1. **`/task:task` with no arguments already does most of it.** Its own ARGUMENTS
   line says: "With no arguments, state the protocol and list the tasks with their
   statuses, and ask which one to take." So a listing exists — it is just buried in
   the skill that also implements, it restates the protocol around the list, and it
   ends by asking which task to take, which a status report must not do.
2. **`dark-factory` already ships `factory-status`**, which does exactly this plus
   grouping by who waits: "waiting on the factory" against "waiting on a human".
   That skill reads the same two files and now reads `main` only, as this protocol
   requires.

The plan's proposal for both is in the open questions.

## Steps

1. **`skills/status/SKILL.md`** — the new skill. Read `docs/tasks/Tasks.md` and
   each task file's frontmatter on `main` (**Where the state lives**: `main` is
   the state, and nothing reads another branch's task file). Print one line per
   open task: `<id> [<status>, <priority>] — <whose move, and what it is>`.
   Finished tasks — `done` and `cancelled` — are counted, not listed, so the
   report is open work. Say plainly that it writes nothing.
2. **Whose move.** The line's tail comes from the status and nothing else, which
   is the whole point of the protocol having named them:
   * yours — `draft` (set `planning` or `planned`), `plan_review` (accept the plan
     with `planned`, or send it back with `planning`), `in_review` (read it, then
     `approved` or `changes_requested`).
   * the AI's — `planning`, `planned`, `in_progress`, `changes_requested`,
     `approved`.
   Derive it from one table in the skill, so a new status cannot be added upstream
   without this file failing a test.
3. **An entry with no `file:` line** has no task file, so its brackets are all
   there is: print it from the brackets and say the task file is not written yet.
   Do not create it — that is `task` and `next-task`.
4. **A bracket that disagrees with its task file.** The task file is the source of
   truth for `status`, and the mirror rule says a human's bracket edit is read back
   when the task is next picked up. This skill picks nothing up, so it reports
   both and names which is which, and does not sync them.
5. **`skills/task/SKILL.md`** — one line under **Cleaning up**, or a short section
   beside it, pointing at the new skill the way **Cleaning up** points at
   `clean-tasks`. No rule moves: the statuses and who owns each transition stay
   where they are, and the new skill reads them.
6. **`README.md`** — the skill table gains a row.
7. **`docs/tasks/README.md`** — the command table gains `/task:status`, beside
   `/task:task`, `/task:next-task` and `/task:clean-tasks`.
8. **`skills/init/templates/Tasks.md`** — check only. The template tells a new
   project what to do, and the command table in `docs/tasks/README.md` is what the
   template's README generates; confirm whether the template needs the row too, or
   whether step 7 covers it.
9. **`CLAUDE.md`** — the "what a change to the protocol touches" table names
   `skills/next-task`, `clean-tasks`, `init`; add `status`.
10. **`.claude-plugin/plugin.json`** — bump the version.
11. **`tests/Test-Plugin.ps1`** — a `Write-Section 'status'` block: the skill file
    exists with frontmatter and a description; every status in the protocol's enum
    appears in the skill's whose-move table (the guard that step 2 buys); the skill
    says it writes nothing; the human-facing files name the command. Then run
    `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## Open questions

1. **The name.** `status` gives `/task:status`, which reads well and is what the
   entry asks for, but Claude Code has a built-in `/status` and the two will sit
   next to each other in the picker. `/task:backlog` has no collision and says
   what it reads rather than what it prints. Proposal: `status`, because the entry
   names it and the namespace already separates them. Confirm or pick the other.
2. **What happens to `/task:task` with no arguments.** Proposal: it stops listing
   and stops restating the protocol, and instead says to run `/task:status` and
   asks which task to take. That removes a duplicate listing and shortens the
   biggest skill file — which the open `reduce skill files` entry wants anyway.
   The alternative is to leave it, and accept two listings that will drift.
3. **`dark-factory`'s `factory-status`.** Not this repository's to change, but this
   task decides whether it still has a job. Proposal: keep it, and have it defer —
   it adds the factory's own framing ("waiting on the factory") and its pre-flight
   knowledge, so it becomes a thin wrapper over this skill rather than a second
   reader of the same files. Needs an entry in that repository either way; say so
   in the `## Result` rather than entering it here.
4. **Does it print the configuration?** The four keys in the frontmatter decide
   what the transitions may do, and a human reading "why did nothing get a branch"
   is reading the wrong file. Proposal: one line at the top with the four values,
   and nothing else about them. Cheap, and it is the question that follows the
   list.
