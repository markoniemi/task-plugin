---
id: take-the-review-outcome-from-the-host
status: done
priority: medium
kind: feature
branch: feature/take-the-review-outcome-from-the-host
---

- Use case C in `docs/UseCases.md`, point 4: with `create_pull_request: true` the human approves the request on GitHub and then has to write `approved` into the task file on `main` by hand as well. Their decision ends up in two places and only the second one moves the pipeline, because the factory never merges a request.
- `in_review` → `approved` is a human's gate because the **decision** is theirs, not because a human has to type it. So let the agent transcribe what the host already recorded against a named reviewer with a timestamp — it copies a fact and judges nothing. Deciding stays out of reach: nothing here lets the agent approve, and the AI review still never sets `approved`.
- A merged request is the stronger signal and needs no new rule about approvals at all: nobody merges a request they rejected. So with a request, a merged request should take `in_review` straight to `done`, and `approved` becomes a state this configuration never occupies.
- That alone only automates the path that ends a task. A human who requests changes still leaves the task at `in_review` forever, and `changes_requested` → `in_review` is already the agent's transition, so that is the path with work waiting behind it. Read `reviewDecision` in the same call and both paths are covered: `gh pr view <branch> --json state,mergedAt,reviewDecision`. `glab mr view <branch> --output json` already returns the whole object.
- No new dependency: `approved` → `done` already makes that exact `gh pr view` call (`skills/task/references/host.md`), and requests cannot be opened without `gh` or `glab` in the first place. There is no host-free alternative — squash merge is the default, so the branch's commits are never ancestors of `main` and `git merge-base --is-ancestor` reports "not merged" for every squashed request.
- A request closed without merging is still `cancelled`, human only. Leave it alone.

# Implementation Plan

## What is broken, in one line

With `create_pull_request: true` the human's decision is recorded on the host and
the pipeline reads the task file, so the human writes it twice and only the second
write moves anything. `docs/UseCases.md` case C, steps 3 and 4, is the whole bug.

## What the agent may read, and what it may never decide

The entry offers two routes and they are not the same size, so this plan picks
one and says why.

* **Transcribing `reviewDecision: APPROVED` into `approved`** makes the agent
  write a status that the protocol reserves for a human. Even as a copy of a fact,
  it means every later reader has to ask whether an `approved` was a human's or a
  transcription, and the one rule this protocol has never bent is that `approved`
  is the human's word.
* **Taking a merged request as `done`** needs no new rule about approvals at all.
  Nobody merges a request they rejected, the merge is the human's own action on
  the host, and `approved` → `done` already reads the host to confirm a merge. The
  agent copies "merged" and judges nothing.

So: **a merged request takes `in_review` straight to `done`**, and with requests
on, `approved` becomes a state the pipeline never occupies. `reviewDecision` is
read in the same call, because `CHANGES_REQUESTED` is the path with work waiting
behind it: `changes_requested` → `in_review` is already the agent's.

The resolution, with requests on and the task at `in_review`:

| What the host says | The agent does |
| :- | :- |
| merged | sets `done`, deletes the local branch |
| `reviewDecision: CHANGES_REQUESTED` | sets `changes_requested` |
| `reviewDecision: APPROVED`, not merged | nothing: reports that the merge is the human's and stays at `in_review` |
| anything else — open, no review yet | nothing: reports that the review is waiting |
| closed without merging | nothing: says so. That is `cancelled`, and `cancelled` is human only |

The agent never writes `approved`, and nothing here lets it approve. A human who
writes `approved` by hand anyway is not stranded: `approved` → `done` keeps
working exactly as it does today, and this plan removes nothing.

## Where the rule goes

`in_review` is a human's gate today, so this adds the first agent-owned transition
out of it — **and only when `create_pull_request` is on.** With requests off
nothing changes anywhere.

The transitions are being split into `references/` files by **split the
transitions into reference files**, which sits at `in_review` as this plan is
written. If it has landed, the new rule goes in
`skills/task/references/pull-request.md`, which already holds the merge check and
is already read at exactly this moment; the index gains a clause on the
`in_review` → `approved` line saying the host's merge is read when requests are
on. If it has not landed, the same text goes in the `in_review` → `approved`
transition in `SKILL.md`. **Do not implement this until that task is `done` or
`cancelled`** — both touch the same transition and the same three test cases, and
sequencing them is cheaper than merging them.

## Steps

1. **`skills/task/references/pull-request.md`** — add the resolution table above
   under its own heading, and extend the host table's "Check it is merged" column:
   `gh pr view <branch> --json state,mergedAt,reviewDecision` and
   `glab mr view <branch> --output json`, which already returns the whole object.
   One call answers both questions, so the agent makes one.
2. **The missing-tool path is already written** in that file — "report it and stay
   where you are". Check it still reads correctly for a task at `in_review`, where
   staying put is the right answer, and add nothing if it does.
3. **The index entry for `in_review` → `approved`** — it stays human only, and
   gains that with `create_pull_request` on the agent reads the host's merge and
   may take the task to `done` or `changes_requested` from there. The sentence that
   must survive is that the agent never sets `approved`.
4. **`approved` → `done`** — unchanged, and say in the `## Result` that it is. A
   human may still set `approved` by hand.
5. **`docs/UseCases.md` case C** — rewrite steps 3 to 5. Step 3 stops being "the
   approval exists in two places" and becomes "the human merges the request"; step
   4 becomes the next pass reading the merge and setting `done`; the bullet under
   it that says "either the human writes both, or something derives the second from
   the first" is the one this task answers, so it becomes the answer. Case A and
   case B are untouched.
6. **`README.md` and `docs/tasks/README.md`** — both describe the `in_review` gate
   to a human. They need one sentence each about the request case, no more.
7. **`tests/Test-Plugin.ps1`**:
   * the request path case must name `reviewDecision` alongside the existing
     `gh pr view` and `glab mr view`;
   * a new case that the protocol states all four outcomes above, so a merged
     request, a rejected one and an approved-but-unmerged one are each written
     down rather than left to be worked out;
   * a new negative case: no transition and no reference file tells the agent to
     set `approved`. Phrase it on the files, not on one section, because
     `Get-ProtocolText` exists for this;
   * the case that `in_review` → `approved` is human only must still pass
     unchanged. If it needs weakening, stop — that is the signal this design went
     wrong.
8. **The budget ceilings** — `pull-request.md` grows by roughly 800 chars, so its
   ceiling and the whole-protocol ceiling both move, in this commit, as
   `CLAUDE.md` requires.
9. `.claude-plugin/plugin.json` — bump `version`.
10. `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## Out of scope

* **`dark-factory`'s `run-factory`.** It is the reader that benefits most, and it
  lives in another repository. Its entry is the user's to write there.
* **Writing `## How to review` into the request body.** Already its own entry,
  `feature: put how to review in the request body`, and it touches the same file.
  Whichever lands second rebases on the first.
* **Reading anything else the host records.** Labels, requested reviewers, check
  runs. Each would be a judgement rather than a transcription.

## Open questions

All three are answered, each confirming the proposal. Nothing is open.

1. ~~**Does `approved` → `done` stay reachable with requests on?**~~ **Answered:
   yes**, untouched. A human who has already written `approved` into the file, or
   who prefers to, must not hit a protocol that no longer has a path for them. Two
   paths reach `done` in case C; the alternative is stranding a status a human set
   by hand.
2. ~~**An approved request that nobody merges.**~~ **Answered: the human must
   merge the request.** The agent reports and stops, every pass, for as long as it
   takes. `approved` → `done` already says merging is the human's, and a factory
   that merges its own work on an approval it read off the host is a different
   protocol. So there is no agent path out of an approved, unmerged request, by
   design — step 1 of the plan writes that down rather than leaving it as an
   omission.
3. ~~**`reviewDecision` is GitHub's field name.**~~ **Answered: yes** — name
   GitHub's field explicitly, and for GitLab read the merge state only. The merge
   is the signal this design rests on and it exists on both hosts; a GitLab
   approval mapping that cannot be tested here is not worth guessing at.

## How to review

The work is on `feature/take-the-review-outcome-from-the-host`, seven files, one
commit. `create_pull_request` is off in this repository, so there is no request to
read — which is also why none of this could be exercised against a live host.

1. `git diff main...feature/take-the-review-outcome-from-the-host --stat` — seven
   files, 94 insertions, 25 deletions. Nothing outside the protocol, the two
   READMEs, `docs/UseCases.md`, the suite and the version.
2. Read `## The outcome at `in_review`` in
   `skills/task/references/pull-request.md`. Five rows; the agent acts on two of
   them. The row to check hardest is `reviewDecision: APPROVED`, not merged →
   **nothing**: that is open question 2's answer, and the one place a reader might
   expect automation and must not find it.
3. Read the `in_review` → `approved` line in `skills/task/SKILL.md`'s index. It
   must still open with **human only** and still say the agent never writes
   `approved`. If that sentence is gone, the design went wrong rather than the
   prose.
4. `powershell -NoProfile -File tests\Test-Plugin.ps1` → `passed 87, failed 0,
   skipped 0`. It was 85 before this task.
5. The two new guards were forced to fail before being trusted, three asserts in
   three runs:
   * `| a review that rejected it | set it back |` in place of the
     `CHANGES_REQUESTED` row → `FAIL every request outcome is written down: a
     rejected request must go to changes_requested`.
   * **the agent never writes `approved`** reworded in *both* files → `FAIL
     nothing tells the agent to set approved: the protocol must say the agent
     never writes approved`. Reworded in `pull-request.md` alone the suite stayed
     green, because `Get-ProtocolText` found `SKILL.md`'s copy — correct, and
     worth knowing: the assertion is about the protocol, not about one file.
   * a row `| `reviewDecision: APPROVED` | set `approved` |` added → `FAIL nothing
     tells the agent to set approved: nothing in the protocol may tell the agent
     to set approved`.
6. `docs/UseCases.md` case C, steps 3 to 5. Step 3 is now "the human merges the
   request" and nothing asks them to write a status. Cases A and B are untouched —
   `git diff main...feature/take-the-review-outcome-from-the-host --
   docs/UseCases.md` shows two hunks, both inside case C.
7. Sizes, on this clean tree: `pull-request.md` 1,858 → 3,586 bytes and
   `SKILL.md` 15,453 → 15,771 against a ceiling of 15,800. That 29-byte headroom
   is real and the next change to `SKILL.md` will hit it.

## Result

All ten steps ran. Step 2 — the missing-tool path — needed no change: "report it
and stay where you are" already reads correctly for a task at `in_review`, where
staying put is the right answer. `approved` → `done` is untouched, as open
question 1 asked: a human who writes `approved` by hand still lands exactly as
before, and the suite's existing cases for that transition passed unchanged.

**What it cost against what the plan said.** The plan estimated
`pull-request.md` would grow "by roughly 800 chars". It grew 1,728, from 1,858 to
3,586 bytes — a factor of 2.2 off, and the reason is the five-row table plus the
three paragraphs that say why two of those rows are deliberately inert. The
rejected-but-written-down cases are most of the weight, and they are the part a
reader cannot work out alone, so the overrun bought the right thing. Ceilings
moved with it: 1,900 → 3,700 for the file, 23,000 → 25,000 for the protocol as a
whole, which is now 24,642 bytes.

`SKILL.md` took 318 bytes for the index clause and sits at 15,771 against a
ceiling of **15,800**. That is 29 bytes of headroom and the next change there
fails the budget case. Deliberate — raising a ceiling nothing has earned is how
this file reached 19,748 in the first place — but it means the next task touching
the index pays for a decision about the ceiling, not just its own change. The
weight the request path added is paid only by a run that opens or reads a
request, which is what the reference file is for.

**The suite went 85 → 87**, and both new cases were forced to fail before being
trusted. One of those probes found something about the split that landed
yesterday: rewording **the agent never writes `approved`** in `pull-request.md`
alone left the suite green, because `Get-ProtocolText` found `SKILL.md`'s copy.
Correct behaviour — the assertion is about the protocol, not about one file — but
it means a presence assertion now tolerates a rule existing in only one of the
places a reader might look. Worth knowing before the next guard is written on
`Get-ProtocolText`.

**What is not tested.** `create_pull_request` is off in this repository, so not
one row of the outcome table has been exercised against a live host. The guards
assert the rules are written down, which is all a prose protocol can assert; the
first real check is a project with requests on. `dark-factory`'s `run-factory` is
the reader that would do it, and that entry belongs in that repository.
