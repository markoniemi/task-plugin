---
id: move-the-branch-rules-into-a-reference
status: done
priority: high
kind: task
---

- `skills/task/SKILL.md` is 16870 bytes against the 17000-byte budget, and loads whole on every `/task:task`. About 130 lines of it matter only with `create_branch` on: **Where the state lives**, most of **Configuration**, **Lazy branches**, and the branch half of **Kinds**.
- A project with `create_branch: false` (ewsslib, dark-factory-plugin) pays for all of it on every call and uses none of it.
- Move them to `skills/task/references/branches.md`, read only when `create_branch` is on, the way the transitions already name their reference files. Keep in `SKILL.md` the key table with defaults and one line per key, so a project without branches still knows what the keys are.
- Check that `next-task`, `clean-tasks` and dark-factory's `run-factory` and `factory-status`, which cite **Where the state lives** by name, still point at the right file.

# Implementation Plan

## What moves to a new `skills/task/references/branches.md`
- From **Where the state lives** (1,461 B): the table of the two homes and its two paragraphs. With no branch the state is always on `main`, so they don't apply without one. The reader rule stays (see Decided 2).
- **Lazy branches**, all of it (1,129 B).
- From **Configuration**: the `squash_on_merge` bullet, and the half of the `commit_state_changes` bullet about *where* the state lives, plus why an unattended agent needs the key on.
- Each section keeps its `##` heading, so a pointer that names it by heading still finds it.

## What stays in `SKILL.md`
- The key table, the precedence order, the bad-value-stops rule, the ceiling rule, and the contradiction between `create_pull_request` and `create_branch`. All of these apply to every project.
- The half of `commit_state_changes` about whether a status change is its own commit, since that applies with no branch too.
- One new line in **Configuration**: with `create_branch` on, read `references/branches.md` now, before any transition, `next-task` or `clean-tasks` step.

## What gets deleted rather than moved
- The table in **Kinds**. It repeats the rule in **Task files** (`branch:` always reads `<kind>/<id>`). That leaves one line: a kind only names the branch.

## Pointers to update
- `next-task` line 15, `implementing.md` lines 10/20/51/60, `landing.md` line 9, `pull-request.md` line 14 (it stays on **Configuration**), `docs/UseCases.md` line 115, and the `references/` lines in `README.md` and `CLAUDE.md`.
- dark-factory's `run-factory` and `factory-status` say "the protocol's **Where the state lives**". That stays true if the heading keeps its name, so I plan **no edit there**.

## Tests
- `the sections the other skills point at still exist`: check each heading in the file that holds it.
- `Get-ProtocolSection` takes a file. The state-rule cases read `branches.md`.
- The `main_branch` case reads all protocol text for the `origin/<main_branch>` line.
- New case: `SKILL.md` tells the agent to read `branches.md` when `create_branch` is on.
- Budgets: `branches.md` gets its own; `SKILL.md` drops to its new size plus a margin, to keep the saving. The whole-protocol budget (28,320 of 28,500 used) goes up by the pointer's few hundred bytes.

## Decided
1. `implementing.md` keeps its 4,500 budget: trim its own text to fit the longer pointers.
2. The reader rule stays in `SKILL.md`. A short `## Where the state lives` remains there, holding the reader rule ("`main` is the state, nothing reads another branch's task file") and one line pointing at `branches.md` for the two homes. `next-task`, dark-factory and the reader-rule test need no change; only the table and its two paragraphs move, under their own heading in `branches.md`.
3. Version `0.24.0`.

## Expected result
- `SKILL.md` goes from 16,851 B to about 11–12 KB for every project. Projects with branches read one more file of about 4–5 KB.

## How to review

- Read commit `f5dd60b`. In `skills/task/SKILL.md`: the **Kinds** table is gone (one line, `<kind>/<slug>`, replaces it); **Where the state lives** keeps only the two-places sentence, a pointer, and the reader rule; **Configuration** gains a line saying to read `references/branches.md` now when `create_branch` is on, and loses the `squash_on_merge` bullet and the where-the-state-lives paragraph; **Lazy branches** is gone.
- Read the new `skills/task/references/branches.md`: **Where the state lives with a branch** (the table, its two paragraphs, why an unattended agent needs the key on), **Lazy branches** (unchanged text), **The merge** (`squash_on_merge`).
- Check nothing was lost: `git show f5dd60b -- skills/task/SKILL.md` and compare each removed paragraph with `branches.md`. The one sentence that did not move is "with no branch nothing is merged" from the `squash_on_merge` bullet, since `branches.md` is never read without a branch.
- Sizes, measured on this checkout: `SKILL.md` 16,851 → 14,392 bytes (budget 17,000 → 14,600); `branches.md` 2,901 (budget 3,100); whole protocol 28,718 (budget 28,500 → 29,000). The saving is about 2.5 KB, not the 5 KB the plan estimated, because the reader rule and most of **Configuration** stayed.
- Run `powershell -NoProfile -File tests\Test-Plugin.ps1`: expect `passed 93, failed 0, skipped 0`. Run and seen. One new case, `the protocol sends a project with branches to branches.md`; five cases now read `branches.md` or the whole protocol instead of `SKILL.md`.
- Not touched, on purpose: `next-task`, `landing.md`, `pull-request.md` and dark-factory's two skills. They cite **Where the state lives** or **Configuration**, both still in `SKILL.md`.
- Then `/plugin` and `/reload-plugins`: version `0.24.0`.
