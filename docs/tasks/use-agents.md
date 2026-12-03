---
id: use-agents
status: plan_review
priority: low
kind: task
branch: task/use-agents
---

- should there be a config value that states whether agents should be used or not?

# Implementation Plan

## This was decided once already

`README.md`'s **Decisions** section holds **No subagent per task**, and it names
its own reopening condition:

> It was declined because the saving is not what it looks like: `/task:task`
> injects the whole protocol into the session before any delegation could happen,
> so the agent reads it a second time and the total spend rises. Delegation buys
> more tasks per session, not cheaper tasks. **Reopening this means first
> splitting the protocol out of the skill a human invokes.**

**That condition is still not met.** `split the transitions into reference files`
landed today, and it split the transitions out of `SKILL.md` — not `SKILL.md` out
of the skill. `/task:task` still injects the whole protocol before anything could
be delegated.

What the split did change is the size of the double read, so the arithmetic is
worth redoing rather than quoting:

| | Chars | ~Tokens |
| :- | -: | -: |
| `skills/task/SKILL.md`, injected by `/task:task` | 15,453 | 3,863 |
| the same file read again by a subagent | 15,453 | 3,863 |
| `references/implementing.md`, read by whichever one implements | 2,997 | 749 |

Inline: **18,450**. Delegated: **33,903**, because the parent pays for a protocol
it then does not use. Before the split those numbers were 18,456 and 36,912, so
the split improved the ratio from 2.00× to 1.84× and changed nothing about the
sign. Delegation still buys a fresh context window, not cheaper tasks, and that is
exactly what the decision said.

## What a configuration key has to do here

Every one of the five existing keys changes what a **named transition** does:

| Key | The transition it changes |
| :- | :- |
| `create_branch` | `planned` → `in_progress`, and whether `branch:` is written at all |
| `create_pull_request` | `in_progress` → `in_review` |
| `squash_on_merge` | `approved` → `done` |
| `commit_state_changes` | every transition that writes a status |
| `pull_request_url` | `in_progress` → `in_review` and `approved` → `done` |

`use_agents` would change none. **No transition in this protocol spawns anything**,
so the key would gate behaviour that does not exist, and the only test it could
earn is that the prose mentions it. That is the difference between a key and a
comment: `create_pull_request: false` is checkable because a transition reads it,
and the suite asserts the transition reads it.

A key that nothing reads is also worse than no key, because a project that sets
`use_agents: false` would reasonably believe it had forbidden something.

## The recommendation

**No key.** Instead, say in the protocol — once, in a sentence — that **whether the
agent delegates to subagents is the harness's business and no transition depends
on it**, and pin that with a test. That turns today's silence into an answer, which
is what the entry is actually asking for, and it costs a line rather than a
configuration surface.

The reasoning belongs where reasoning lives: `README.md`'s **No subagent per task**
gains the recomputed numbers above, so the next person to ask does not have to
measure again.

Two alternatives, both rejected, with the reason:

* **Add the key now and leave it advisory.** Rejected: unenforceable, untestable,
  and it invites the belief that setting it forbids something.
* **Add the key when something spawns agents.** Not rejected — deferred. If a
  transition ever delegates, that task adds the key with the transition that reads
  it, in the same commit, the way every existing key arrived. This plan's job is to
  make that the obvious path rather than leaving the question open.

## Steps

1. **`skills/task/SKILL.md`** — one sentence, in **Configuration**, after the
   precedence list: no transition spawns a subagent, so whether the agent delegates
   is the harness's and not configured here; a key arrives with the transition that
   reads it. Nowhere else: it is the kind of rule a reader needs once.
2. **`README.md`** — extend **No subagent per task** with the numbers above
   (18,450 inline against 33,903 delegated, 1.84×) and with the fact that the
   transitions split did not meet the reopening condition it names. Keep it a
   decision record, not a plan.
3. **`tests/Test-Plugin.ps1`** — two cases:
   * the protocol says delegation is not configured, matched across whitespace the
     way the other prose assertions are;
   * a negative case: no skill file and no reference file names a `use_agents` key,
     so a later task cannot add one without the transition that reads it. It joins
     the negative group beside `user_config` and `plan:`.
4. **No branch.** This task writes no code, and `branch:` names a branch that is
   never created (**Lazy branches**). The frontmatter keeps the key, which is what
   that rule is for.
5. `.claude-plugin/plugin.json` — bump `version`.
6. `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## Out of scope

* **`dark-factory`'s fan-out.** That plugin runs up to three tasks a pass and is
  the one reader that would genuinely act on such a key. It is another repository,
  and if it wants the switch it should be entered there — see open question 2.
* **Splitting `SKILL.md` out of the skill a human invokes**, which is the real
  reopening condition. It is a bigger change than this entry asks for and would be
  its own task, whose first job is measuring whether a skill can point at a
  protocol file rather than carry it.
* **`backlog.so`.** `README.md` already names it as this decision taken the other
  way, with the worktree and claim machinery that makes it safe. Nothing to add.

## Open questions

1. **Is a sentence in the protocol worth 150 characters on every invocation?** My
   proposal: yes. The question has now been asked twice — once in `README.md`'s
   decision and once as this entry — and an agent reading the protocol has no way
   to reach the `README.md` answer. If you read the balance the other way, the
   alternative is answering it in `README.md` only and skipping step 1, which keeps
   the protocol at its current size and leaves the agent to guess.
2. **Does `dark-factory` want this key?** It is the only real consumer, and the
   precedent there is bad: it already carries `pr_host_url`, which duplicates this
   protocol's `pull_request_url` in a place this protocol never reads. If the switch
   is wanted, the clean shape is a key in `Tasks.md` frontmatter that this protocol
   defines and names a reader for — which is the deferred alternative above, not
   this plan. Your call whether to enter it there.
3. **Should the negative test forbid the name `use_agents` specifically, or any
   key the protocol does not define?** My proposal: the specific name. A general
   rule would have to enumerate the five keys and would fail the moment a sixth is
   added legitimately, which `take the review outcome from the host` may yet do.
