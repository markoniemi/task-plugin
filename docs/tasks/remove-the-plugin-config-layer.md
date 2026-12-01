---
id: remove-the-plugin-config-layer
status: done
priority: medium
kind: task
branch: task/remove-the-plugin-config-layer
---

- The four configuration keys have two homes: `docs/tasks/Tasks.md` frontmatter and
  the plugin's `userConfig` in `.claude-plugin/plugin.json`, which the protocol reads
  as precedence level 2. Remove the second, so `Tasks.md` is the only place a
  configuration value lives.
- The keys describe the repository, not the person: they decide how work lands in
  that git history, so every human and every agent on the backlog must read the same
  values. A `userConfig` value is per-machine and uncommitted, so the same clone
  behaves differently elsewhere.
- It is also half-broken. The protocol text handed to `/task:task` in this repository
  rendered `create_branch` as `false` against its own declared default of `true`, and
  delivered `squash_on_merge` and `commit_state_changes` as the literal strings
  `${user_config.squash_on_merge}` and `${user_config.commit_state_changes}`. Only the
  `Tasks.md` frontmatter winning kept the runs correct.

# Implementation Plan

## What changes

Precedence goes from three levels to two:

| | Before | After |
| :- | :- | :- |
| 1 | `docs/tasks/Tasks.md` frontmatter | `docs/tasks/Tasks.md` frontmatter |
| 2 | the plugin's `userConfig`, via `${user_config.X}` | — |
| 3 | the defaults in the protocol's own table | the defaults in the protocol's own table |

Nothing else about the four keys changes: the same names, the same defaults, the
same ceiling reading, the same `commit_state_changes` behaviour.

## Why nothing is lost

`skills/init/templates/Tasks.md` already ships all four keys with their defaults in
its frontmatter, so a project initialised by `/task:init` states its own
configuration from the first commit. That is the job `userConfig` was doing, except
that `init` does it in a committed file. A project that hand-writes `Tasks.md` and
omits a key falls through to the defaults table, which is unchanged.

What goes with the layer: the four entries in the `/config` UI, and the ability to
override a key per machine. The second is the defect, not a feature — a repository
level key answered per person is how two agents on one backlog disagree.

## Steps

1. **`.claude-plugin/plugin.json`** — delete the whole `userConfig` object, lines
   14-39. The key is optional in a plugin manifest, so the file is valid without it;
   it ends after `"keywords"`. Bump `version` to `0.14.0` in the same edit.
2. **`skills/task/SKILL.md`** — in **Configuration**, delete the level-2 item (lines
   186-190, the `${user_config.X}` sentence) and renumber level 3 to 2. The lead-in
   stays "Precedence for each key, highest first". Nothing else in that section moves:
   the table, the ceiling paragraph, the `squash_on_merge` paragraph and the
   `commit_state_changes` paragraphs are all about what the keys mean, not where they
   are read from.
3. **`README.md`** — two edits in **Configuration**:
   * line 81, "The plugin asks for four values when you enable it, and `/config` shows
     them" → the four values are the frontmatter at the top of the project's
     `docs/tasks/Tasks.md`. This sentence currently introduces the table, so it has to
     introduce it still.
   * lines 90-91, "Those answers are per user, so a project states its own in YAML
     frontmatter at the top of its `docs/tasks/Tasks.md`, which wins over them" →
     there is nothing left to win over. The frontmatter block that follows it stays,
     as the example of what to write; it just stops being the override and becomes
     the configuration.
4. **`docs/tasks/README.md`** — line 91, "Omit a key and the value falls back to your
   own answer in `/config`, then to the default above" → omit a key and it falls back
   to the default above. The rest of that paragraph, including "The AI reads these keys
   itself", is unaffected.
5. **`skills/init/templates/`** — check only, no edit expected. The template's
   frontmatter and its explanation of the four keys never mentioned `/config` or the
   plugin's own configuration, so it should already read correctly. Confirm by
   grepping the templates for `config`.
6. **`docs/UseCases.md`** — check only. It holds why the keys are set the way they are
   in each of the three deployments, not where they are read from, and a grep for
   `/config` finds nothing in it today. Confirm nothing asserts the three-layer
   scheme.
7. **`tests/Test-Plugin.ps1`** — four changes in `Write-Section 'plugin configuration'`
   and one below it:
   * line 352, `the manifest declares all four configuration options` — **invert it**
     rather than deleting it: assert `$manifest.userConfig` is `$null`, and say in the
     case name and the comment why. A plain deletion lets the block come back in a
     year with no test noticing, and the protocol text would then contradict the
     manifest silently. Keep the loop over the four keys, pointed at the protocol's
     own defaults table instead, so the defaults are still guarded somewhere.
   * line 367, `no userConfig option carries a key Claude Code would reject` — delete.
     It exists to keep a `userConfig` option's fields legal, and there are no options.
   * line 192, `$script:ConfigOptionKeys` — delete with it; line 372 is its only use.
   * line 381, drop `'${user_config.'` from the rule list in
     `the protocol states the keys, the layers and the precedence`, and rename the case
     to drop "the layers" if the rename reads better. The other eight rules stay.
   * lines 602-604, the assertion that `plugin.json`'s `commit_state_changes`
     description says "where the state lives" — delete those three lines. The same
     case already asserts the sentence in `README.md`, `docs/tasks/README.md` and
     `skills/init/templates/Tasks.md` at lines 592-600, so the guard survives in the
     three files that will still exist.
8. **`CLAUDE.md`** — check only. Its table names `.claude-plugin/plugin.json` as
   holding "`version`, bumped with every change", which stays true and becomes the
   whole truth.
9. Run `powershell -NoProfile -File tests\Test-Plugin.ps1` and expect green. The suite
   is the only command in this repository.
10. After the version bump, `/plugin` then `/reload-plugins` before invoking the
    plugin's skills here, per `CLAUDE.md`. Worth doing deliberately on this task: the
    cached copy is the thing that served the broken `${user_config.X}` text, and a
    reload is how you see the layer actually gone.

## How this lands

No code, five files edited and three checked — a documentation and manifest change, so
it is a branch with one commit and a squash merge, like the protocol changes before it.

## Open questions

1. **Does `userConfig` stay declared but empty, or go entirely?** Proposal: go
   entirely, and let step 7's inverted test hold the line. An empty object is a
   half-measure that still shows the plugin in `/config` with nothing to set.
2. **Does this repository's own `Tasks.md` frontmatter change?** Proposal: no. It
   already states all four explicitly, which is exactly what the new single layer
   wants. Nothing to do, but worth saying so in the `## Result` because a reader will
   wonder.
3. **`dark-factory-plugin`.** Its own `userConfig` holds `max_tasks_per_run`,
   `review_skill` and `review_rounds`, which describe the operator rather than the
   repository, so by this task's own test they belong there and stay. But its
   `docs/DarkFactory.md` and `README.md` describe the task configuration it requires,
   and may name the plugin-config layer. Proposal: check it, and if it does, say so in
   the `## Result` and leave an entry in that repository rather than editing another
   plugin from here.

## Result

Five files edited, three checked, one commit on
`task/remove-the-plugin-config-layer`. The suite stays at 79 cases: one was
deleted, one added.

The three open questions, as answered:

1. **`userConfig` is gone entirely**, not left empty. The manifest test inverted, as
   the plan proposed: `the manifest declares no configuration of its own` asserts
   `$manifest.userConfig` is `$null`, so the block cannot come back without a
   failure. Its old job — guarding that the four defaults are written down somewhere
   — moved to a new case, `the protocol table states every key and its default`,
   which matches each key's row in `skills/task/SKILL.md` against
   `$script:ConfigDefaults`. The defaults are therefore still guarded, now against
   the only file that states them.
2. **This repository's own `Tasks.md` frontmatter is unchanged.** It already stated
   all four explicitly, which is what the single layer wants.
3. **`dark-factory-plugin` needs no entry for this.** Nothing in it names the task
   plugin's precedence layer, and its three operator keys are untouched. Checked by
   grep for `user_config`, `userConfig`, `/config`, `per user`, `per machine` and
   `precedence` across the whole repository.

Four things the plan did not foresee:

* **`pr_host_url` is the next test of this rule, and it is already live.** The
  `dark-factory` manifest gained it in 0.4.0, and the entry you just added here —
  `pull request url [planning, high]` — says it belongs to this plugin. It is a
  repository-level fact: the host of *this* repository's remote, which every agent
  reading the backlog must resolve the same way. So when it moves here it belongs in
  the `Tasks.md` frontmatter, not in a `userConfig` this task has just removed. That
  task should not re-open the layer to carry one key.
* **It would be the first non-boolean key.** **Configuration** opens with "Four keys
  decide what the transitions may do. All four are booleans", and `pr_host_url` is a
  string with `""` meaning "derive it from `origin`". That sentence and the
  "neither `true` nor `false` is not guessed at" rule both need widening, which is
  that task's work, not this one's.
* **The `/task:init` seeding was never written down.** `skills/init/templates/Tasks.md`
  has shipped all four keys with their defaults all along, which is the whole reason
  nothing is lost here — but no human-facing file said so, and with the plugin's own
  defaults gone it is now the only thing that gives a new project a stated
  configuration. `README.md` gained a sentence for it.
* **`skills/init/` and `docs/UseCases.md` needed no edit**, as the plan guessed, and
  `CLAUDE.md` needed none either: its table already described `plugin.json` as holding
  "`version`, bumped with every change", which has become the whole truth rather than
  part of it.

Nothing about the four keys' meaning changed: same names, same defaults, same ceiling
reading, same `commit_state_changes` behaviour. Only where a value may be written.

## How to review

The work is the one commit on `task/remove-the-plugin-config-layer`. Read it in this
order — the deletions first, then what replaced them.

1. `git diff main task/remove-the-plugin-config-layer -- .claude-plugin/plugin.json`
   — 26 lines of `userConfig` gone, `version` at `0.14.0`, and the file still valid
   JSON ending after `keywords`.
2. `git diff main task/remove-the-plugin-config-layer -- skills/task/SKILL.md` — in
   **Configuration**, precedence is now two items. Check the replacement paragraph
   says what the old level 2 said in reverse: the plugin asks for nothing, so a key
   is written down in the project or left at its default.
3. `git diff main task/remove-the-plugin-config-layer -- README.md docs/tasks/README.md`
   — three sentences. The thing to check is that neither file now claims a layer that
   does not exist: grep the branch for `/config` and expect only the install lines
   in `README.md`.
4. `git diff main task/remove-the-plugin-config-layer -- tests/Test-Plugin.ps1` — the
   inverted case, the new defaults case, the deleted strict-fields case and
   `$script:ConfigOptionKeys` with it, and the three removed lines in the
   `commit_state_changes` case. The same case still asserts that sentence in
   `README.md`, `docs/tasks/README.md` and `skills/init/templates/Tasks.md`.
5. Check out the branch and run the suite — `main`'s copy of it is the old one:

   ```
   git checkout task/remove-the-plugin-config-layer
   powershell -NoProfile -File tests\Test-Plugin.ps1
   ```

   Expect `passed 79, failed 0, skipped 0`. Ran on the branch, green.

6. To see the layer actually gone rather than only read about it, merge first, then
   `/plugin` and `/reload-plugins`, and invoke `/task:task` with no arguments: the
   **Configuration** section it injects should show two precedence items and no
   `${user_config.` anywhere. I could not run this step — the cached plugin copy is
   what serves that text, and reloading it is yours.
