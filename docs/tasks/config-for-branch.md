---
id: config-for-branch
status: done
priority: high
kind: task
branch: task/config-for-branch
---

- older repos may use master, not main
- some workflows use 'develop' branch to keep main clean
- some project may use epic branch where feature are merged, and epics are merged into main only by human
- how to overcome this? have a config for main branch name? 'main_branch'? would this also change factory plugin?

# Implementation Plan

## What is hard-coded today

`main` is the state, the merge target and the PR base in 33 places across
`skills/task/SKILL.md`, `references/implementing.md`, `references/landing.md`,
`references/pull-request.md`, `skills/next-task/SKILL.md` and
`skills/init/templates/Tasks.md`. The protocol cannot run on `master` or `develop`
without a rewrite, which is the problem this entry names.

## Proposed rule

A new key, `main_branch`, in the `Tasks.md` frontmatter, default `main`. It names the
branch that holds the state, the squash target in `approved` → `done`, and the base of
every request. Validated like the other keys: a string that `git check-ref-format
--branch` accepts, and that exists locally when used. Anything else: stop and ask.

## Steps

1. `skills/task/SKILL.md`: add `main_branch` to the Configuration table and to the
   precedence list. Replace the literal `main` with "the `main_branch` branch" where it
   names the state; keep the word `main` only in the default.
2. `references/implementing.md`, `references/landing.md`, `references/pull-request.md`:
   the same substitution in their commands (`git merge --squash`, `gh pr create --base`,
   `glab mr create --target-branch`, `git merge-base --is-ancestor`).
3. `skills/next-task/SKILL.md` and `skills/init/templates/Tasks.md`: the same, and the
   template's frontmatter gains `main_branch: main` as a visible default.
4. `tests/Test-Plugin.ps1`: one case asserting the key is in the table and precedence
   list, and one asserting `git check-ref-format --branch` is named as the validation.
   The existing `main` assertions stay where the default is meant.
5. Raise budgets in the same commit, only as far as the rule needs. Bump
   `.claude-plugin/plugin.json` to 0.23.0. Run the suite.
6. Out of this repo: `dark-factory-plugin` must read the same key. Its own entry.

## Open questions for a human

- **Epic branches.** A key does not cover "feature → epic → main, epic merged by a
  human". That is a second level of branch, not a different name for the trunk. Propose
  it stays out of this task; a `develop` workflow is covered by `main_branch: develop`.
  Do you want epics here, or in their own entry?
- **Name.** `main_branch` as in the entry, or `base_branch`? Propose `main_branch`,
  since the protocol speaks of `main` throughout.
- **Verification.** A throwaway repo with `main_branch: master` runs the full cycle. This
  repo cannot run it without changing its own key.

### answers

1. out of scope
2. main_branch
3. ok

# How to review

base: up to date

1. Branch `task/config-for-branch`, diff against `main`: `skills/task/SKILL.md`, the Configuration table row for `main_branch`, the precedence block, the validation sentence and the "not a permission" bullet; the `<main_branch>` commands in `references/implementing.md` (base check and merge) and `references/pull-request.md` (`--base` and `--target-branch`); the template `skills/init/templates/Tasks.md` frontmatter line; the test case `main_branch names the state branch, defaults to main, and is validated`; `plugin.json` at 0.22.0.
2. Run `powershell -NoProfile -File tests\Test-Plugin.ps1` on the branch: passed 91, failed 0. Run by the agent.
3. Throwaway repo on `master`, run by the agent: `git check-ref-format --branch master` accepts it; `git merge-base --is-ancestor master task/x` reports moved (exit 1); `git merge master` on the branch is clean; `git merge --squash` into `master` and branch deletion work. The same commands the protocol gives, with `master` in place of `main`.
4. Deviation from the accepted plan: the plan said to replace every literal `main`. I kept `main` in the prose, since the Configuration table now defines it as `main_branch`, and changed only the commands (`<main_branch>`). Fewer edits, and one definition to read. Say if you want the prose rewritten too.
5. Not run: the protocol in a real `master` or `develop` project. The throwaway covers the git commands, not the agent's own reading of the rules.
6. The factory plugin, `dark-factory-plugin`, must read the same key. Its own entry there.