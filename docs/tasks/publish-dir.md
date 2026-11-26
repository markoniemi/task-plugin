---
id: publish-dir
status: planned
priority: high
kind: task
branch: task/publish-dir
---

The repository contains files that should not be published with the plugin. Move
the plugin files to a `plugins` directory and publish it.

# Implementation Plan

Today the repository root *is* the plugin: `.claude-plugin/marketplace.json` lists
one entry with `"source": "./"`. So everything at the root ships to whoever
installs it — `docs/` (including this project's own backlog), `tests/`,
`.github/`, `.gitlab-ci.yml`, `CLAUDE.md`, `docs/context-audit.md`. The fix is to
give the plugin its own directory and point the marketplace entry at it.

The layout the docs describe for a marketplace repository holding its own plugins:
a relative `source` resolves from the directory that holds `.claude-plugin/`, and
the plugin's manifest lives at `<plugin root>/.claude-plugin/plugin.json`.

## Target layout

```
.claude-plugin/marketplace.json   the marketplace, stays at the root
plugins/task/.claude-plugin/plugin.json
plugins/task/skills/              task, next-task, clean-tasks, init
README.md  CLAUDE.md  docs/  tests/  .github/  .gitlab-ci.yml   <- not shipped
```

What ships is `plugins/task/` and nothing else. The repository's own
`docs/tasks/` backlog stays at the root, where it is this project's work rather
than part of the published plugin, and `tests/` stays at the root because it
tests the plugin from outside it.

## Steps

1. `git mv` the plugin files: `.claude-plugin/plugin.json` →
   `plugins/task/.claude-plugin/plugin.json`, and `skills/` →
   `plugins/task/skills/` (all four skills and
   `skills/task/references/host.md`). Root `.claude-plugin/` keeps
   `marketplace.json` alone.
2. `.claude-plugin/marketplace.json` — `"source": "./plugins/task"`. The entry
   name stays `task` and must keep matching `name` in `plugin.json`, which is
   the most common reason an install fails.
3. `.claude-plugin/plugin.json` — bump `version` to `0.10.0`.
4. `tests/Test-Plugin.ps1` — add `$plugin = Join-Path $root 'plugins/task'` beside
   `$root` (line 16) and resolve every plugin-owned path against it:
   `Get-JsonFile` for `plugin.json`, `Get-SkillFrontmatter`, and each
   `Join-Path $root 'skills/...'` (~40 of them, a mechanical replacement).
   `docs/tasks/*`, root `README.md` and `CLAUDE.md` keep resolving against
   `$root`. Then:
   * the marketplace case asserts `'./plugins/task'` as the entry source, and
     that the entry name equals `plugin.json`'s `name`;
   * the `claude plugin validate` case validates the plugin directory — check
     during implementation whether the CLI also wants the root for the
     marketplace manifest, and validate both if it does;
   * one new case asserts the published surface: `plugins/task/skills` and
     `plugins/task/.claude-plugin/plugin.json` exist, and no `skills/` directory
     and no `plugin.json` are left at the root.
5. `CLAUDE.md` — the path table in **What a change to the protocol touches** gets
   the `plugins/task/` prefix on the skill rows and on `plugin.json`; the test
   command does not move.
6. `README.md` — the `skills/task/SKILL.md` pointers (lines 35, 139, 183, 187),
   the `--plugin-dir` and `claude plugin validate` lines (18, 121) and the
   "both the plugin and its marketplace" line (7) all name the new path. `Install`
   itself is unchanged: `/plugin install task@task-plugin` still works.
7. `docs/tasks/README.md` and `skills/init/templates/` describe a *consuming*
   project, not this repository's layout, so nothing in them changes.
   `docs/context-audit.md` is a dated record of an audit — leave it as written.
8. Verify: `powershell -NoProfile -File tests\Test-Plugin.ps1`,
   `claude plugin validate` where step 4 lands, and `claude --plugin-dir
   plugins\task` loading the four skills.
9. Publish. Pushing `main` to `github.com/markoniemi/task-plugin` and checking
   `/plugin marketplace add markoniemi/task-plugin` →
   `/plugin install task@task-plugin` against the pushed copy is outward-facing
   and stays the human's; the task is `done` once the move is merged.

## Open questions

1. **`plugins/task/` or `plugin/`?** The plan assumes `plugins/task/`: it is the
   layout the marketplace docs use, and it leaves room for a second plugin in the
   same marketplace. `plugin/` would be shorter and say "one plugin, forever".
2. **`0.10.0` or `1.0.0`?** Nothing a user writes changes — no status, no
   transition, no task file shape — so the plan says `0.10.0`. A first published
   release is an argument for `1.0.0`.
