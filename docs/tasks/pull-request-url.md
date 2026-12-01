---
id: pull-request-url
status: done
priority: high
kind: task
branch: task/pull-request-url
---

- from dark-factory-plugin, pull request url belongs to task plugin.

# Implementation Plan

**Rewritten after the answers at the end of this file.** Three of them changed the
work:

* Answers 1 and 2 turn out to be the same rule. Bitbucket is out of scope, and
  reaching a self-hosted GitHub or GitLab is an edge case not worth supporting — so
  the protocol drives `github.com` and `gitlab.com`, and **every other host is
  refused by name**. One sentence covers both, and the `GH_HOST` work the first plan
  carried is gone with the unverifiable step that went with it.
* Answer 4 names the key after the entry rather than keeping `dark-factory`'s
  `pr_host_url`.

## What the entry is about

`dark-factory` shipped a `pr_host_url` key in its own `userConfig` in 0.4.0, from
its `pull-request-url` task. The key names the base URL of the host where requests
are created and tracked, for a repository whose `origin` is not that host.

But the factory never opens a request. **This** protocol does:
`skills/task/references/host.md` reads `git remote get-url origin`, picks `gh` for a
`github.com` remote and `glab` for a GitLab one, and writes the URL back as the task
file's `pr:` line. So the key is configured in one plugin and acted on by another,
and the plugin that acts on it cannot read it. That is what the entry means by
"belongs to task plugin".

It is also repository-level by the rule `remove the plugin config layer` just landed
here: which host reviews a repository's work is a fact about that repository, not
about the person running the agent, so it belongs in `docs/tasks/Tasks.md`
frontmatter.

## What the key does

`pull_request_url`, a string, empty by default (answer 4 names it; see step 1).

| Its value | What the protocol does |
| :- | :- |
| empty or absent | Read the host from `git remote get-url origin`, exactly as today. |
| a `github.com` URL | Drive the request with `gh`. |
| a `gitlab.com` URL | Drive the request with `glab`. |
| anything else | **Refuse by name.** |

The refusal is the substance of this task, and answers 1 and 2 are both inside it: a
self-hosted GitHub, a self-hosted GitLab and a Bitbucket repository all land there.
`in_progress` → `in_review` stops before it opens anything, names the configured URL
as the place a human must open the request by hand, and leaves the task at
`in_progress`. The protocol already refuses a missing or unauthenticated `gh`/`glab`
that way, so this is the same rule reaching further rather than a new kind of rule.

What the key is **not**: a second way to create a request. It replaces the host
derivation and nothing else, and it never opens anything `create_pull_request` has
not permitted.

The factory's half of this — reporting the URL in a pass and in `factory-status` —
already works and is not touched: it reads the `pr:` line the protocol writes.

## Scope

**In:** the fifth key, the host resolution it replaces, and the refusal.

**Out:** driving any host but `github.com` and `gitlab.com` (answers 1 and 2), and
removing `pr_host_url` from `dark-factory`. Two homes for one key is exactly what
this repository just removed, so its copy should go — but editing another plugin from
here is not this task's to do, and entering work in that repository is a human's.

## Steps

1. **The key's name is `pull_request_url`** — confirmed, and nothing to decide. It is
   the entry's name in the convention the other four keys already use. Hyphens would
   have parsed, since the key pattern is `[A-Za-z0-9_-]+`, but it would have been the
   only hyphenated key in the file.
2. **`skills/task/SKILL.md`, Configuration** — the section's shape changes, because
   this is the first key that is not a boolean:
   * Its opening line is "Four keys decide what the transitions may do. All four are
     booleans." Make it five, four booleans and one string.
   * A table row: `pull_request_url`, default `""`, "Where requests are created and
     tracked, when `origin` does not say."
   * The validation rule currently reads "A value that is neither `true` nor `false`
     is not guessed at: stop and ask the human to fix it." It becomes per key: that
     rule for the four booleans, and for `pull_request_url` a value that is not a URL
     with a scheme and a host.
   * Its own short paragraph after the `commit_state_changes` ones: not a ceiling and
     not a default either — empty means derive the host from `origin`, a value
     replaces that derivation, and a host that is neither `github.com` nor
     `gitlab.com` is refused rather than attempted.
3. **`skills/task/references/host.md`** — the file that actually resolves the host,
   16 lines today. It gains a resolution order above its table (the four rows of
   **What the key does**), and the refusal under it: name the configured URL, say a
   human must open the request there, leave the task at `in_progress`. Its closing
   rule stands unchanged and now covers one case more — never fall back to a local
   merge to get around a host you cannot drive.
4. **`skills/task/SKILL.md`, `in_progress` → `in_review`** — it already says to read
   `host.md` "now", so the mechanics stay there. One sentence is needed on the
   outcome: the task stays `in_progress`, because a status claiming review is waiting
   when no request exists is worse than stopping.
5. **`README.md`** — a fifth row in the configuration table, and a sentence in the
   `create_pull_request` area: the protocol derives the host from `origin`,
   `pull_request_url` replaces that derivation, and only `github.com` and
   `gitlab.com` can be driven — anything else is refused by name. Self-hosted
   instances are named as unsupported here, since that is the one place a reader
   looks before configuring it.
6. **`docs/tasks/README.md`** — the same fifth row. Its "Omit a key and the value
   falls back to the default above" sentence still reads correctly for a string
   default, so check rather than edit.
7. **`skills/init/templates/Tasks.md`** — the key does **not** go in a new project's
   frontmatter (answer 3). The paragraph under it that explains the keys gains one
   sentence saying the key exists, that empty means the host comes from `origin`, and
   that only GitHub and GitLab can be driven.
8. **`docs/UseCases.md`** — check only. Case C is the deployment that opens requests,
   and a grep for `origin`, `host`, `gh` and `glab` finds one line in it, about where
   the human's gate is. Nothing there states how the host is resolved, so nothing
   should need editing; confirm.
9. **`tests/Test-Plugin.ps1`** — the configuration model in it is boolean-only, so
   this is the real work:
   * `$script:ConfigDefaults` (line 190) is a flat key → boolean map that
     `Get-TaskConfig` and `the protocol table states every key and its default` both
     read. It needs a type per key: a second map, `$script:ConfigTypes`, naming
     `pull_request_url` as a string and the rest as booleans.
   * `Get-TaskConfig` (line 193) throws `"$key must be true or false"` for any value
     that is not `true` or `false`. It must throw that only for a boolean key, and
     carry a string key's value verbatim.
   * The defaults-table case has to match `""` in a markdown table cell, which is not
     a bare `true`/`false` — check how the row is written before asserting on it.
   * Its regex is `^([A-Za-z0-9_-]+):\s*(\S+)\s*$`, so `pull_request_url:` with
     nothing after it does not match and the key keeps its default. That is the
     behaviour wanted, and it should become a test rather than an accident.
   * New cases: the key defaults to empty; a URL is carried through verbatim; a
     boolean key still refuses a URL; the protocol states the key, states that not
     every key is a boolean, and states the refusal and the two drivable hosts.
   * `all four set` (line 615) and any other case name counting to four.
10. **`.claude-plugin/plugin.json`** — bump to `0.15.0`. There is no `userConfig` to
    add anything to any more, which is the point.
11. Run `powershell -NoProfile -File tests\Test-Plugin.ps1`.

## What cannot be proved here

Nothing in this repository exercises the key. It runs with
`create_pull_request: false`, so no task file ever gets a `pr:` line and no
transition ever reads `host.md`. The refusal is reachable only with
`create_pull_request: true` and a non-GitHub, non-GitLab `pull_request_url`. The
review will say so rather than claim a run that did not happen — the suite checks
that the protocol **states** the rules, which is what a markdown protocol can be
tested for.

## Open questions, answered

1. **Is Bitbucket in scope?** — **no.** It becomes one case of the refusal, with no
   separate entry needed unless driving Bitbucket is wanted later.
2. **How far does "names the host" go?** — **edge case, no need to support.** So
   self-hosted GitHub and GitLab are refused by name like any other host, and the
   `GH_HOST` and `glab`-host instructions the first plan carried are dropped. This is
   what removed the unverifiable step from the task.
3. **Does the key ship in the `init` template's frontmatter?** — **no.** Step 7.
4. **Keep the name `pr_host_url`?** — **no: `pull_request_url`**, the entry's name in
   the convention the other four keys use. Confirmed, so step 1 states it rather than
   assuming it.
5. **Set together with `create_pull_request: false`?** — **nothing.** Ignored
   silently, like any configuration for a thing that is switched off.

### answers

1. no
2. edge case, no need to support
3. no
4. "pull-request-url"
5. nothing

## Result

Seven files, one commit on `task/pull-request-url`. The suite is 81 cases, up from
79: two new, and three existing ones widened. Every step landed as planned — the
two checks (`docs/UseCases.md`, `docs/tasks/README.md`'s fallback sentence) needed no
edit, as the plan guessed.

Four things worth recording:

* **A test asserted prose that wraps, and failed for the wrong reason.** The first
  run failed one case: "the protocol must say an undrivable host is refused by name".
  The protocol does say it — but it is written `**refused by\nname**`, wrapped across
  a line, so a literal `refused by name` match found nothing. Every multi-word
  assertion on prose now uses `\s+` between the words, with a comment saying why.
  This is a trap for any future test of this protocol: the text is hard-wrapped at 80
  columns, so a phrase long enough to be worth asserting is long enough to wrap.
* **The defaults-table case needed extending 40 minutes after it was written.**
  `remove the plugin config layer` added `the protocol table states every key and its
  default` as the new home for the defaults guard, rendering each expected cell as
  `true` or `false`. A string key's cell is `""`, so it grew a per-type branch. The
  guard worked — it failed the moment the table and the model disagreed, which is
  exactly what it was added for.
* **Typing the keys is a second map, not a restructure.** `$script:ConfigDefaults`
  stays a flat key → value map, and `$script:ConfigTypes` names each key's type
  beside it. Nesting the two into one map would have touched all four of its readers
  for no gain.
* **`pull_request_url:` with no value keeps the default**, because the model's key
  pattern is `^([A-Za-z0-9_-]+):\s*(\S+)\s*$` and an empty value matches no `\S`.
  That is the behaviour wanted, so it is now a case (`a url with no value`) rather
  than an accident waiting to be broken.

One follow-up, in the other repository and a human's to enter: `dark-factory`'s
`pr_host_url` is now a duplicate of this key in a place the protocol does not read.
Its own three keys — `max_tasks_per_run`, `review_skill`, `review_rounds` — describe
the operator and stay.

## How to review

Nothing is pushed (`create_pull_request: false`), so the work is the branch
`task/pull-request-url`, one commit, seven files. Read the rule first, then what
enforces it.

1. `git diff main task/pull-request-url -- skills/task/references/host.md` — the file
   is rewritten rather than patched, so read it whole on the branch. Check three
   things: the resolution table (empty → `origin`, set → that URL and `origin` is not
   consulted), that the tool comes from the host whichever way it was resolved, and
   that the closing never-fall-back-to-a-local-merge rule now covers the refusal too.
2. `git diff main task/pull-request-url -- skills/task/SKILL.md` — four changes in
   **Configuration**: the opening line counts to five and says four are booleans, the
   table's fifth row, the validation rule split per key, and the key's own two
   paragraphs. Plus one sentence in `in_progress` → `in_review` saying a refused host
   leaves the task at `in_progress`. The thing to check is that nothing says the key
   can open a request `create_pull_request` has not permitted.
3. `git diff main task/pull-request-url -- README.md docs/tasks/README.md skills/init/templates/Tasks.md`
   — a table row in each of the first two, a paragraph in `README.md` after the
   sentence about picking the tool from the remote, and a paragraph in the template.
   The template's frontmatter is deliberately **not** touched: four lines, not five.
4. `git diff main task/pull-request-url -- tests/Test-Plugin.ps1` — `$script:ConfigTypes`,
   the one-line string branch in `Get-TaskConfig`, the per-type expected cell in the
   defaults case, two new cases in the frontmatter table (`a host url`, `a url with no
   value`), `all four set` renamed to `all five set` and given a URL, and the two new
   cases. Check that the boolean rule is still enforced: `a value that is not a
   boolean is rejected` now rejects a URL given to `create_pull_request` as well as
   `create_branch: yes`.
5. Run the suite on the branch — `main`'s copy of it is the old one:

   ```
   git checkout task/pull-request-url
   powershell -NoProfile -File tests\Test-Plugin.ps1
   ```

   Expect `passed 81, failed 0, skipped 0`. Ran on the branch, green.

**Not run, and it cannot be run here.** This repository has
`create_pull_request: false`, so no transition ever reads `host.md` and nothing
exercises the resolution or the refusal. Proving the refusal needs
`create_pull_request: true` and a `pull_request_url` on a host neither `gh` nor
`glab` drives. What the suite does check is that the protocol **states** the rules —
the key, the `origin` fallback, the two drivable hosts, the refusal, and that a
refused task stays at `in_progress` — which is what a markdown protocol can be
tested for.
