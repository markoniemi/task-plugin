---
id: reduce-skill-files
status: done
priority: low
kind: task
branch: task/reduce-skill-files
---

- skill files are long, is there something that can be removed?
- use ponytail to reduce?
- use caveman rules to simplify language

# Implementation Plan

## What it costs today, measured

| File | Chars | ~Tokens |
| :- | -: | -: |
| `skills/task/SKILL.md` | 19,748 | 4,937 |
| `skills/next-task/SKILL.md` | 2,283 | 571 |
| `skills/clean-tasks/SKILL.md` | 2,301 | 575 |
| `skills/init/SKILL.md` | 1,947 | 487 |
| `skills/task/references/host.md` | 1,508 | 377 |

One file is the whole question. `docs/context-audit.md` measured it at 14,031
chars on 2026-11-12 and named this task as the owner of the cut (finding C2);
three weeks later it is **19,748, up 41%**, because `plan_review`,
**Where the state lives** and `pull_request_url` all landed in it. The cut is
worth doing and so is stopping the regrowth.

All four skills load it whole — `next-task/SKILL.md:8` and
`clean-tasks/SKILL.md:8` say "Read the protocol first", `init/SKILL.md:8-10`
points at it — so no task operation, a two-file cleanup included, costs less
than ~4,940 tokens of protocol.

Section sizes, which is where the cut has to come from:

| Section | Lines |
| :- | -: |
| **Transitions** | 113 |
| **Configuration** | 84 |
| **Kinds** | 37 |
| **Where the state lives** | 28 |
| **Task files** | 26 |
| **Creating a task** | 23 |
| **Lazy branches** | 16 |
| **Starting from the task name** | 11 |
| **Shell** | 8 |
| **Cleaning up** | 4 |

## The safety net, and what it actually pins

81 cases, and most of the ones that read `SKILL.md` match a single keyword or a
short phrase written with `\s+`, so prose around them can go: `ceiling`,
`contradiction`, `status-only`, `next commit that has content`,
`reset, amended or force-pushed`, `Four are booleans`, `no prefix means`,
`stripped`, `only ever set by a human`, `does not assert`,
`something to commit`, `fast-forward`, `not run`, `restate`.

Three assertions are **proximity** rules, and they are the ones a cut will trip:

* `(?s)Lazy branches.{0,600}commit_state_changes`
* `(?s)in_progress.{0,200}commit_state_changes`
* `(?s)pull_request_url.{0,300}refused\s+by\s+name`

They cap how far apart two pinned strings may drift, so moving a sentence out of
a section can fail even when nothing was deleted. Expect that failure and read it
as the suite doing its job.

A second group is negative — cutting cannot break it, but rewording can revive
what it forbids: `user_config`, `git show <branch>`, `whichever is newer`,
`hotfix/<slug>`, `one commit per task`, `plan:`.

## Steps

1. **Baseline.** Record `(Get-Item skills\task\SKILL.md).Length` and the suite's
   totals line, both for the `## Result`.
2. **Configuration (162-245, 84 lines).** Four paragraphs say "X is / is not a
   ceiling" in the same shape, one per key. State the ceiling rule once, then one
   line per key that departs from it. The table, the precedence list and the
   frontmatter block stay — the block is what a human copies, and it stays four
   lines, as the `pull_request_url` task decided.
3. **Transitions (262-374).** Three cuts, no rule lost:
   * `planned` → `in_progress` says "`planned` is human-set, so implement it"
     three times over (280-287, 295-297). Once, plus the rejection route.
   * `in_progress` → `in_review`: the three shapes a `## How to review` may take
     (312-317) are the longest stretch of prose in the file. One sentence, keeping
     `not run` and `restate`.
   * `approved` → `done`: keep the commands and `fast-forward`; the `-D`
     rationale is two sentences where one does.
4. **Kinds (56-92).** The four-line example block restates the table under it.
   Keep two lines — a prefixed heading and a bare one, which is what
   `no prefix means` demonstrates. Fold the `hotfix` aside and the
   colon-in-a-title aside into one bullet each.
5. **The repeated consequence.** `commit_state_changes`'s effect is stated in
   **Where the state lives**, **Configuration**, **Lazy branches** and three
   transitions. Keep the canonical statement where the section of that name is,
   and make the rest pointers — within the two proximity windows from above,
   which require the key's own name to stay in **Lazy branches** and in
   `planned` → `in_progress`.
6. **Run the suite.** A failure here is information, not an obstacle: it names
   prose a past task pinned on purpose. Put that prose back; never weaken an
   assertion to make a cut fit.
7. **Measure.** Chars before and after, and the same for the invocation cost
   (chars ÷ 4). Target below.
8. **A guard against regrowth** (open question 2): a case asserting
   `skills/task/SKILL.md` stays under a stated ceiling, with the number in one
   place and raised deliberately when a new rule earns it. +41% in three weeks is
   the argument for it.
9. `.claude-plugin/plugin.json` — bump `version`.

## Target

**14,000 chars, −29%, ~1,440 tokens off every task operation.** Reaching it on
prose alone is the bet this plan makes; if the cut stalls above it I will say so
in the `## Result` rather than start moving sections to hit a number.

## Out of scope, with the reason

* **Moving a section to `references/`** — the audit's option 2 for **Kinds**, and
  **Configuration**'s explanations would be the better candidate. Measure after
  the prose cut, as the audit says. The risk is silent: an agent that does not
  follow the pointer gets the slug rule or the precedence wrong and nothing
  fails. `host.md` is a safe precedent only because both transitions that need it
  say "read that file now".
* **The other three skills.** 2,283 / 2,301 / 1,947 chars, nearly all of it
  rules that exist nowhere else. Trimming them is noise next to the main file.
* **Teaching `clean-tasks` and `init` to load less than the whole protocol.** The
  real second lever: a cleanup pays ~4,940 tokens for about five facts. But
  inlining those facts is a second copy of the statuses, which `CLAUDE.md`
  forbids by name — "a second copy of a rule is worse than no copy". Its own
  entry if you want it; see open question 3.

## Open questions

1. **ponytail.** It is installed — a plugin at 5.3.3, "lazy senior dev mode", and
   `/ponytail-audit` reports "what to delete, merge or split" and changes nothing
   itself. But it judges *code*, and here the prose **is** the product, with 81
   tests pinning its wording. Shall I run `/ponytail-audit` first and fold what it
   finds into the cut, apply ponytail's own level while cutting, or leave it out?
   My proposal: leave it out — `docs/context-audit.md` already did this analysis
   against this repository, and this plan is built on it.
2. **The ceiling test in step 8** — worth having, or an arbitrary number that will
   block a rule the protocol needs? My proposal: have it, generous (15,000 if the
   cut reaches 14,000), as a prompt to think rather than a wall.
3. **Does the `clean-tasks` / `init` lever get its own entry?** Yours to enter if
   so; I will not add it from here.
4. **How far may the "why" go?** Proposal: cut an explanation that a reader could
   derive from the rule beside it; keep one that forbids a tempting wrong action,
   like "Nothing else justifies `-D`". That line is prose by this plan's own
   measure and a guardrail by its content. Say if you read the balance
   differently, because it decides roughly a third of the cut.

## Result

**19,748 → 18,456 chars, −6.5%, about 320 tokens off every task operation.** The
plan aimed at 14,000 and **missed it by a long way.** Prose was not where the
weight is: after cutting every explanation I could defend cutting, what remains is
rule. Per section, in lines: **Configuration** 84 → 75, **Kinds** 37 → 32,
**Transitions** 113 → 109, **Where the state lives** 28 → 26, 387 → 365 overall.
Reaching 14,000 needs the structural change this plan put out of scope, and the
numbers above are what there is to decide it on.

What went, by kind rather than by line:

* **Configuration** said "X is / is not a ceiling" four times, once per key, in the
  same shape. It now states the ceiling rule once and lists the three keys that
  depart from it.
* `planned` → `in_progress` said "`planned` is human-set, so implement it" three
  times over, in three paragraphs. Once.
* **Kinds** opened with a four-line example block restating the table beneath it.
  Two lines, which is what `no prefix means` needs to demonstrate.
* Smaller: the `## How to review` shapes, the slug check, the `kind:` bullet, the
  `-D` rationale, the reflog sentence, "whatever the task turns out to cost".

New case `every skill file stays within its budget` caps all five files —
`skills/task/SKILL.md` at 19,000, the rest near their current size. The argument
for it is in the measurement: the protocol grew **41%** in the three weeks after
`docs/context-audit.md` sized it, one defensible change at a time, with nothing
watching the sum. The ceiling is a prompt to think, not a wall, and `CLAUDE.md`
says to raise it in the same commit as the rule that earns it.

**The open questions were never answered**, because the status went to `planned`
while the plan was still being written. `planned` means implement, so I implemented
under the plan's own proposals and recorded it here:

1. **ponytail: left out.** It judges code, and `docs/context-audit.md` had already
   done this analysis against this repository.
2. **The ceiling test: added**, at 19,000 rather than the 15,000 the plan floated,
   because the cut did not reach 14,000. A ceiling under the file's real size is
   not a guard, it is a broken build.
3. **No entry for the `clean-tasks` / `init` lever.** Still yours.
4. **The third bullet — "use caveman rules to simplify language" — arrived with the
   `planned` flip**, and I read it as the answer to question 4: cut harder, keep the
   rule exact. It is the style the surviving prose is written in.

Three things worth knowing:

* **The suite's proximity assertions are the real constraint, not its keywords.**
  `(?s)pull_request_url.{0,300}refused\s+by\s+name` caps how far apart two pinned
  strings may drift, so a restructure can fail with nothing deleted. Writing the
  `pull_request_url` bullet, I had the refusal about 370 chars from the key's name
  and had to reorder the sentence to bring it inside the window. The suite caught
  nothing afterwards, because that reorder happened before the first run.
* **I corrupted two files with my own shell command.** A
  `Get-Content | Set-Content -Encoding utf8` round-trip to flip one `status:` line
  double-encoded every `—` and `→` in `Tasks.md` and in this file and added a BOM:
  PowerShell 5.1 reads a BOM-less UTF-8 file as ANSI. Committed as `f099777`,
  repaired in `97ce94b` by restoring both files and redoing the edit with the
  editor. Both commits stay in history, and `CLAUDE.md` gained the rule.
* **A rule the cut could not touch.** `commit_state_changes`'s effect is stated in
  four sections, and two of those are *pinned in place* by
  `(?s)Lazy branches.{0,600}commit_state_changes` and
  `(?s)in_progress.{0,200}commit_state_changes`. Step 5 of the plan wanted to
  collapse them into pointers; the suite says a reader of either section must find
  the key named there, which is a deliberate decision by the task that added those
  assertions, not slack.

The structural change this `## Result` calls for is now entered as **split the
transitions into reference files**, with the section measurements above as its
starting point.

## How to review

1. `git checkout task/reduce-skill-files`, then
   `powershell -NoProfile -File tests\Test-Plugin.ps1` → `passed 82, failed 0,
   skipped 0`. On `main` it is 81: the new budget case is on the branch.
2. The claim, measured: `(Get-Item skills\task\SKILL.md).Length` on each branch →
   19,748 on `main`, 18,456 here. Ran both. Note that
   `git show <ref>:skills/task/SKILL.md | Measure-Object -Character` gives 18,854
   and 17,614 instead, because the pipeline drops the line endings — comparable to
   each other, not to the two numbers above.
3. `git diff main task/reduce-skill-files -- skills/task/SKILL.md` — read
   **Configuration** first, which is where most of the cut is. The question to ask
   of each hunk is whether a rule left with the words.
4. The guard: grep the suite for `stays within its budget`. Check the ceilings are
   above today's sizes, and read the comment for why the numbers are what they are.
5. To see it fail on purpose, append ~640 characters to `skills/task/SKILL.md` and
   re-run:
   `FAIL  every skill file stays within its budget / skills/task/SKILL.md is 19099
   chars, over its 19000 budget`, `passed 81, failed 1`. Ran, then
   `git checkout -- skills/task/SKILL.md` and green again.
