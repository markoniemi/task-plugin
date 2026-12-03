---
id: split-the-transitions-into-reference-files
status: done
priority: medium
kind: task
branch: task/split-the-transitions-into-reference-files
---

- `skills/task/SKILL.md` is loaded in full by all four skills, and **Transitions**
  is the largest section in it. A run executes one transition and pays for nine.
- Split the transitions into `references/` files, read at the moment the
  transition is chosen, the way `host.md` is read at the moment a request is
  opened. Move the conditional parts of **Configuration** out with them.
- Rename `references/host.md` to `references/pull-request.md`.
- `reduce skill files` cut 6.5% from prose and recorded that the rest of the
  weight is rule, not explanation, so only a structural change reaches it.

# Implementation Plan

## What it costs today

`skills/task/SKILL.md` is **18,456 chars (~4,610 tokens)** on
`task/reduce-skill-files`, by section:

| Section | Chars | ~Tokens |
| :- | -: | -: |
| **Transitions** | 5,824 | 1,456 |
| **Configuration** | 3,672 | 918 |
| **Where the state lives** | 1,424 | 356 |
| **Creating a task** | 1,232 | 308 |
| **Kinds** | 1,117 | 279 |
| **Task files** | 1,068 | 267 |
| **Lazy branches** | 800 | 200 |
| **Backlog mirror** | 745 | 186 |
| **Starting from the task name** | 596 | 149 |
| **Shell** | 295 | 74 |
| **Cleaning up** | 166 | 42 |

Two sections are 52% of the file. Every invocation of `task`, `next-task`,
`clean-tasks` and `init` pays for all of it.

## Why a pointer is safe here

`host.md` works because `create_pull_request` is off by default, so most runs
never read it — and because **both transitions that need it say "read that file
now"**, at the moment they need it. A pointer with no such moment is a silent
failure: an agent that does not follow it gets the rule wrong and nothing fails.

**Transitions has that moment already.** Step 3 of **Starting from the task name**
says "run the transition its `status` calls for in **Transitions**". That sentence
becomes "read the file this index names for that status, now". One status is
known, one file is read.

**Configuration does not have one**, which is why this plan moves only the parts
of it that do. Every transition reads a key, so the table, the precedence and
`commit_state_changes` stay inline.

## The design

`## Transitions` becomes an index: one line per transition, naming who owns it and
where the detail is. Three kinds of entry:

* **A human-only gate** — `draft` → `planning`/`planned`, `plan_review` →
  `planned`/`planning`, `in_review` → `approved`, and setting `cancelled`. The
  whole rule is "not yours, stop", so it stays in the index. No file.
* **`planning` → `plan_review`** — three lines today. Stays inline; a file for it
  would cost more than it saves.
* **The rest** — two files, grouped so that a single run reads one of them:

| File | Transitions | ~Chars |
| :- | :- | -: |
| `references/implementing.md` | `planned` → `in_progress`, `in_progress` → `in_review`, `changes_requested` → `in_review` | 2,500 |
| `references/landing.md` | `approved` → `done`, and picking a `cancelled` task up | 2,900 |
| `references/pull-request.md` | the host, renamed from `host.md`, plus the `pull_request_url` rules | 2,100 |

Three files, not four: **Configuration's error paths stay inline** (answered, open
question 2). A file read only when the frontmatter is already wrong is a file an
agent meets for the first time while something is broken, and 700 chars is not
worth that.

The grouping follows what a run does, not what the statuses are called: a run
that starts at `planned` implements and reaches `in_review` in the same pass, so
those transitions belong together. `cancelled` sits with `approved` → `done`
because both are terminal and both delete a branch.

## What it saves

| | Chars | ~Tokens |
| :- | -: | -: |
| `SKILL.md` today | 18,456 | 4,610 |
| `SKILL.md` after | ~13,700 | ~3,425 |
| a planning or read-only run | ~13,700 | ~3,425 |
| an implementing run | ~16,200 | ~4,050 |
| a landing run | ~16,600 | ~4,150 |

Every path is cheaper than today, and the paths that do no transition at all —
`clean-tasks`, `init`, `next-task` reporting, `/task:task` with no arguments — are
**26% cheaper**, which is where this repository spends most of its invocations.

Two answers moved that number: `configuration.md` skipped keeps 700 chars inline,
and an index that states each transition's outcome costs ~500 more. The first plan
said ~12,500 and 32%. Both are deliberate, and both buy something a smaller file
would not have: the error paths stay where an agent already is when a value is
wrong, and the index answers "what happens next" without a second read.

## Steps

1. **`references/pull-request.md`** — `git mv skills/task/references/host.md
   skills/task/references/pull-request.md`, so the rename is one rename in the
   history rather than a delete and an add. Then move the `pull_request_url`
   bullet out of **Configuration** into it; that bullet is already half a summary
   of this file.
2. **`references/implementing.md`** — move the three transitions verbatim, then
   add a one-line lead-in naming which statuses it covers. Verbatim first,
   reworded second if at all: a move and a rewrite in one step cannot be reviewed.
3. **`references/landing.md`** — the same for `approved` → `done` and the
   `cancelled` pick-up rules.
4. **`skills/task/SKILL.md`** — **Transitions** becomes the index. Each line names
   the transition, who owns it, **what it does in one clause**, and then either the
   rule itself for a gate or `see references/<file>.md — read that file now`. So
   `**\`in_progress\` → \`in_review\`** — the agent's: sets \`in_review\`, and
   opens a request when requests are on; see \`references/implementing.md\` — read
   that file now.` Keep the status list intact: it is what tells a reader which
   transitions exist.
5. **Step 3 of Starting from the task name** — say that the transition's detail is
   in the file the index names, and that it is read then.
6. **The other three skills** — `next-task`, `clean-tasks` and `init` open with
   "Read the protocol first". That stays true and now costs less. Check each for a
   sentence that assumes the transitions are in `SKILL.md`.
7. **`tests/Test-Plugin.ps1`** — the real work, and the rest of this plan depends
   on it. Two helpers:
   * `Get-ProtocolText` — `SKILL.md` plus every file in `references/`, joined.
     Every assertion that a **rule is present** reads this, so moving a rule
     cannot look like deleting it. The case
     `the request path names both hosts and their commands` already does this by
     hand for two files; this generalises it.
   * `Get-Transition <from> <to>` — finds a transition's block in whichever file
     holds it. Every assertion about one transition reads this.

   Then re-point the cases that currently regex `SKILL.md` for a transition:
   `the approved to done transition states both merge shapes`,
   `both transitions that need the host file name it`,
   `the implementation transition owns the documentation`,
   `the review handover is part of reaching in_review`,
   `cancelling is human-only and never rewrites what landed`,
   `the squashed commit message is the project-s, not the plugin-s`,
   `the protocol states both routes out of draft, and both are human only`,
   `the protocol says planned without a plan means implement it`,
   `a plan waits for a human at plan_review`, `the agent never sets planned`,
   `the branch is created only when there is something to commit`,
   `every status name survives in the task skill`.
8. **The two proximity assertions** in `the protocol states both sides of
   commit_state_changes`:
   `(?s)Lazy branches.{0,600}commit_state_changes` and
   `(?s)in_progress.{0,200}commit_state_changes`. The second reads a transition
   that is moving, so it must read the moved text. Keep both as windows rather
   than dropping them — they are what stops the key's two readings drifting apart.
9. **New guards**, three of them:
    * every status in the enum appears in the index, and every transition the
      index names resolves to a file that exists;
    * each transition appears in **exactly one** file, so two copies of a rule
      cannot grow;
    * every index line that points at a file says **read that file now**, which is
      the sentence that makes the pointer safe.
10. **`every skill file stays within its budget`** — lower `SKILL.md`'s ceiling to
    what the cut actually achieves, ~13,700 by the estimate above, and add a
    ceiling for each new file. The ceilings are the point of the exercise, so they
    get set to the measurement, never to what the plan hoped for.
11. **`docs/UseCases.md`, `README.md`, `docs/tasks/README.md`** — grep for
    `host.md` and for claims about where the transitions are. `README.md` and
    `docs/tasks/README.md` name neither today, so expect no edit.
12. `.claude-plugin/plugin.json` — bump `version`.
13. `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## Out of scope

* **`docs/context-audit.md`** names `host.md` four times as the precedent for a
  split. It is a dated report from 2026-11-12, not live documentation, so it keeps
  the name the file had when it was written. Say so in the `## Result` rather than
  editing the record.
* **Moving Kinds**, which is the audit's own option 2. 1,117 chars, and
  **Creating a task** reads it on every new task. Not worth a file.
* **Teaching `clean-tasks` and `init` to read less than the whole protocol.** This
  task makes the whole protocol smaller, which is most of what that would have
  bought. Still its own entry if anyone wants it.

## Open questions

1. ~~**The two file names.**~~ **Answered: `implementing.md` and `landing.md`.**
2. ~~**`references/configuration.md`**~~ **Answered: skipped.** Those rules stay in
   **Configuration**, three new files rather than four, and the saving drops from
   ~32% to ~28% on a run that executes no transition.
3. ~~**Does the index repeat the transition's outcome?**~~ **Answered: yes**, one
   clause per transition, so a reader answers "what happens next" without opening
   a file — which is what `/task:task` with no arguments has to do. Costs ~500
   chars of index, which the estimates above now carry.
4. ~~**Is `pull-request.md` the whole rename?**~~ **Answered: confirmed**, even
   though that file also holds the merge check for `approved` → `done`.

Nothing is open. The plan is ready to be accepted or sent back.

## Result

**`skills/task/SKILL.md`: 18,456 → 15,453 chars, −16.3%.** Per section,
**Transitions** 5,824 → 2,940 and **Configuration** 3,672 → 3,568. The whole
protocol, `SKILL.md` plus the three reference files, is 22,596.

What a run costs now, against the plan's estimates:

| The run | Today | Planned | Actual |
| :- | -: | -: | -: |
| no transition — `clean-tasks`, `init`, `next-task`, `/task:task` bare | 18,456 | ~13,700 | **15,453** |
| planning a task | 18,456 | ~13,700 | **15,453** |
| implementing | 18,456 | ~16,200 | **18,450** |
| landing | 18,456 | ~16,600 | **17,741** |

**The read-only paths are 16% cheaper, not 26%, and the implementing path is a
wash.** Both numbers come from the same miss: the index is 2,940 chars where the
plan assumed about 1,500. Two things it did not price — the outcome clause per
transition, which open question 3 asked for, and the
`${CLAUDE_PLUGIN_ROOT}/skills/task/references/<file>.md` pointer, 56 chars and
written six times. The second is worth its cost: a bare `references/x.md` is not
resolvable from where a skill runs.

So the structural change did reach what the prose cut could not — 16% against
6.5% — and it reached it on the paths this repository actually spends its
invocations on. It does not make implementing cheaper, and nothing in the design
was ever going to: that path reads the transitions it executes.

What moved, and what did not:

* `references/pull-request.md` is `host.md` renamed, as one rename in the history
  (git records it at 80% similarity), plus the `pull_request_url` bullet from
  **Configuration**.
* `references/implementing.md` holds `planned` → `in_progress`,
  `in_progress` → `in_review` and `changes_requested` → `in_review`;
  `references/landing.md` holds `approved` → `done` and the cleanup after a
  cancelled task.
* The three human-only gates and `planning` → `plan_review` stayed in the index,
  whole. **Configuration** stayed inline, as open question 2 decided.
* `README.md` needed an edit after all, which step 11 expected not to: it called
  `SKILL.md` the home of "the transitions", which is now an index. `CLAUDE.md`
  gained a row for `references/`. `docs/context-audit.md` keeps the old name, as
  planned — it is a dated report.

**The test work is the part worth reading.** Two helpers: `Get-ProtocolText`
joins `SKILL.md` with every file in `references/` — discovered, not listed — so
every assertion that a rule is *present* reads all of them and moving a rule
cannot look like deleting it; `Get-Transition <from> <to>` returns one
transition's block from whichever file holds it, taking the longest match, since
the index line and the detail both match. Twelve cases now use them and no longer
care where a transition lives. Three guards are new, and each was made to fail on
purpose before being trusted — the commands and their output are in
`## How to review`.

Three things worth knowing:

* **A file's size moves with its line endings.** `core.autocrlf` is on, so a file
  I wrote with LF gained a byte per line the moment git checked it out —
  `landing.md` went 2,243 → 2,288 while I was setting ceilings against it, and
  `implementing.md` 2,950 → 2,997. The budget case now says what its numbers are
  measured on. Had the headroom been tighter the ceilings would have passed here
  and failed in CI.
* **I broke this repository's own encoding rule while testing the guards.** To
  prove one guard fires I edited `SKILL.md` with
  `(Get-Content -Raw) -replace ... | Set-Content -Encoding utf8` — the exact
  round-trip `CLAUDE.md` forbids, added by the previous task after it corrupted
  two files the same way. The suite stayed green, because no assertion matches a
  character that double-encodes. Restored with `git checkout --`, verified by
  first bytes and a grep for `â`, and the probes were redone with the editor. The
  rule was there and I still did it: a rule in `CLAUDE.md` is not a guard, and
  only the suite is.
* **One guard had to be weakened on purpose.** "Each transition appears in exactly
  one file" assumed the reference file repeats the index's heading. The
  `cancelled` entry does not work that way — the gate is whole in the index and
  only the cleanup moved, under its own heading. The guard now asks that at most
  one reference file carries a transition's heading, and that a file the index
  names is at least about that status. It caught this on its first run.

## How to review

1. `git checkout task/split-the-transitions-into-reference-files`, then
   `powershell -NoProfile -File tests\Test-Plugin.ps1` →
   `passed 85, failed 0, skipped 0`. On `main` it is 82.
2. The claim, measured on a clean tree:
   `Get-ChildItem skills\task\SKILL.md, skills\task\references\*.md | Select-Object Name, Length`
   → 15,453 / 2,997 / 2,288 / 1,858. On `main`, `SKILL.md` alone is 18,456.
3. `git diff main..task/split-the-transitions-into-reference-files -- skills/task/SKILL.md`
   — read the new **Transitions** section as a whole. The question to ask of each
   line is whether it says enough to choose the transition without opening a file,
   and nothing more.
4. That nothing was lost in the move, rather than trusted: on the branch,
   ```
   $old = (git show main:skills/task/SKILL.md) -join "`n"
   $oldSec = [regex]::Match($old, '(?s)\n## Transitions\n(.*?)(?=\n## Cleaning up)').Groups[1].Value
   ```
   then compare its words against the new index plus both new reference files. Ran
   it; it reported `lost words:` with nothing after it.
5. The three guards, each forced to fail and then reverted with
   `git checkout -- <file>`:
   * dropped `— read that file now` from the `approved` → `done` index line →
     `FAIL every pointer in the index says to read the file now`, `passed 84, failed 1`.
   * appended a second `**\`in_progress\` → \`in_review\`**` heading to
     `landing.md` → `FAIL no transition is written out in two files /
     in_progress -> in_review is written out in implementing.md and landing.md`.
   * pointed that same index line at `references/merging.md` →
     `FAIL the index covers every status and resolves every pointer / the index
     points at references/merging.md, which does not exist`, and the duplication
     guard fired too, naming the file that does hold it.
6. `.claude-plugin/plugin.json` is `0.17.0`, so `/plugin` then `/reload-plugins`
   before invoking the plugin's skills here again.
