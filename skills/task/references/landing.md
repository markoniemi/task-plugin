# Landing a task, and picking a cancelled one up

The two terminal paths, and both delete a branch: `approved` → `done`, and what
you do when you next pick a `cancelled` task up. The index in
`skills/task/SKILL.md` sends you here.

**`approved` → `done`** — how the work lands depends on what was permitted. With
`commit_state_changes` off, this merge is also what brings `main`'s copy of the
task file and its brackets up to date (see **Where the state lives**):

* No branch, or a branch `branch:` names that was never made: there is nothing to
  merge, so `squash_on_merge` decides nothing. Set `done` and mirror it.
* A branch and no request: merge it into `main`, delete the branch, set `done`.
  How you merge is `squash_on_merge`:
  * On — the default — squash the branch into one commit:

    ```
    git merge --squash <branch>
    git commit -m "<message>"
    git branch -D <branch>
    ```

    `-D` here only because git does not record a squashed branch as merged and
    `-d` refuses it. Nothing else justifies `-D`.
  * Off: merge it fast-forward and delete the branch with `git branch -d`.
* A request: the host merges it, not you, and the host squashes and deletes the
  branch by its own settings, so `squash_on_merge` decides nothing here either.
  Check that it is merged as
  `${CLAUDE_PLUGIN_ROOT}/skills/task/references/pull-request.md` describes — read
  that file now. Merged: delete the local branch and set `done`. Not merged yet:
  say so and stop, because merging it is the human's.

**Picking a `cancelled` task up.** Setting `cancelled` is a human's, and nothing
transitions out of it; this is only the cleanup you do when you meet one:

* A branch the task made, never merged: delete it with `git branch -D <branch>`.
  Its commits stay reachable through the reflog until `gc` collects them, which is
  the only undo this needs.
* Commits already on `main` — the task was reverted, or the project has no
  branches: **name them and stop.** Never revert, reset or force-push to undo a
  cancelled task. Reverting published work is the human's call, and they ask for
  `git revert` by name.
* Nothing committed: nothing to do.

A cancelled task established nothing, so no documentation follows it.
