# Spec: personal Herdr adjustments that survive updates

## Goal

Intent: rebuild the two personal adjustments on top of the 0.1.21 `main`
layout and its `sheet-side` sidebar, and retire the 0.1.18 clones.

Goal: after any Herdr update, bringing the adjustments forward is one step.
It either finishes cleanly or stops and names the adjustment that needs
porting by hand. A stale build never keeps running unnoticed.

## Design

- All adjustments live as one patch, `adjustments/sheet-side.patch`, against
  the shipped `sheet-side` mod. This spec says what each one does, so it can
  be ported by hand.
- `adjustments/rebase.ps1` builds `mods/my-sheet-side` and
  `layouts/my-main.json` from the shipped `sheet-side` and `main` plus the
  patch.
- `my-sheet-side` raises a warning when it was built for another Herdr
  version.
- `AGENTS.local.md` tells any agent how this setup works.

## Done when

- `rebase.ps1` on 0.1.21 builds both files. `herdr-app check` passes for
  `my-sheet-side`, and `herdr-app status` shows `my-main` with no errors.
- Running `rebase.ps1` again succeeds and changes the content of neither
  `mods/my-sheet-side` nor `layouts/my-main.json`.
- With a patch hunk made unappliable (a context line in the patch edited for
  the test, then restored), `rebase.ps1` exits nonzero, names the file and
  hunk, and leaves the Herdr home unchanged. The same holds when the check
  fails.
- `rebase.ps1 -Save` on an unedited build reproduces the same patch.
- In the running app, each adjustment meets its rules below. The git line
  is checked on a screenshot with `space_marks` color and letter, an
  emoji-named space and a worktree.
- With the recorded version changed to another one, the warning shows once
  when the mod starts, and not again until the mod restarts.
- Switching to `main` shows the shipped sidebar.
- The four old clone folders are gone.

## Verified facts

Checked on 2026-12-11 on Windows with herdr-app 0.1.21 and hc 0.1.23.

- `my-main` is the 0.1.18 `main` with only its spaces and agents blocks
  pointed at `my-spaces` and `my-agents`. It was compared with the 0.1.18
  copy kept in `layouts/.state/main.json`. `settings.json` and `keys.json`
  hold no layout-specific changes.
- `my-agents` adds Claude sub-agent rows, as described in
  `subagent-rows-spec.md`. `my-spaces` moves the git info under the space
  name. Neither adds a timer.
- In 0.1.21 `main` uses `sheet-side` in four blocks (`props.part`: `top`,
  `spaces`, `agents`, `foot`), plus `sheet-tabs`, `sheet-pane`, `files` and
  `changes`. It has layout options (`pane_gaps`, `sidebar_button`,
  `space_marks` with `color` or `letter`, `helpers`). The root has no
  `title`.
- `sheet-side` has `agents.js`, `main.js`, `menus.js`, `sidebar.js`,
  `spaces.js` and `mod.json` (`{ "place": "none" }`), all with CRLF line
  endings, as is `layouts/main.json`. Git has `core.autocrlf=true` set for
  the whole machine. It opens its own popups with `mod: "sheet-side"` in `main.js`
  and `spaces.js`. It references no `mods/sheet-side/` asset paths. Its sort
  menu opens the shipped `agents` mod.
- `sheet-side` shows no Claude sub-agent rows. It shows the git info after
  the name (`gitTail`, capped at 110 px).
- In `sheet-side/agents.js`, helpers (`hc run` sub-agents) come from
  `tree(parent)`. A helper row's id is `helper-<top-level address>-<address>`.
  Clicking a helper runs `pane.focus` if the helper is listed, else
  `terminal.peek`. A top-level row's urgency covers its helpers. The fold
  choice per agent is saved across restarts, and the `helpers` option sets
  where it starts. A blocked helper forces the fold open. The narrow rail
  shows no helper rows. Outside the rail, every address in a helper tree is
  hidden from the top level unless pinned. `setAgentOrder` gets top-level
  agents only.
- In `sheet-side/spaces.js` a row is 28 px for a worktree and 30 px
  otherwise. The name starts after a 13 px branch icon indented 22 px for a
  worktree, an 18 px letter mark with `space_marks: letter`, or a 15 px dot
  or emoji cell otherwise, each followed by a 9 px gap.
- `hc get` still reports `foreground` (`name: "claude.exe"` for Claude
  sessions). With no sub-agents running, `records` is empty or absent.
- `updates().app.version` gives the running app version.
  `readTextFile`, `appHome`, `checking` and `notify` with
  `level: "warning"` exist.
- Shipped layouts and mods are replaced on every start. An edited shipped
  file is moved to `<name>-edited` on the next start. Clones are never
  updated. Herdr writes `gpui-kit.d.ts` and `jsconfig.json` into mod
  folders, including personal ones, on start and on `herdr-app check`.
  Personal folders in the Herdr home, like `adjustments/`, are not
  touched, and `AGENTS.local.md` is never written by Herdr.
- PowerShell 7 and git 2.54 are installed.
- `data/my-agents/store.json` holds only the status-change times behind the
  ages in the agents list. `data/my-spaces` is empty. Besides
  `my-main.json`, only `layouts/.state/my-main.json` and `seen.json` name the
  old clones.

- Confirmed during the build on 0.1.21:
  - Claude Code reports a sub-agent as a record with an id like
    `a615ea9116723d0be`, `app: "claude-code"`, `state: "working"` and the
    task as `title`. It reports a background command the same way, with an
    id like `bzu8gguxq`. A finished one's record is removed.
  - `terminals()` carries `records` and `foreground`, and the mod re-renders
    when only `records` changes: rows came and went without a timer.
  - The written `my-main.json` is accepted like a clone (no layout error).
  - `updates().app.version` has the same form as `herdr-app --version`'s
    number (`0.1.21`).
  - PowerShell's `ConvertTo-Json` writes CRLF on Windows.

## Requirements

### Files

```
adjustments/
  SPEC.md              this spec
  sheet-side.patch     every adjustment, against the shipped sheet-side
  rebase.ps1           builds my-sheet-side and my-main
  previous-build/      the build a run replaced, overwritten on the next run
  subagent-rows-spec.md  moved here from the Herdr home, as background
AGENTS.local.md        how this setup works, for agents
```

- `mods/my-sheet-side` is build output. A hand edit there is kept only by
  running `-Save` afterwards.
- `layouts/my-main.json` is never edited by hand. Clicks live in
  `layouts/.state`, option choices in `settings.json`.

### `rebase.ps1`

Runs in PowerShell 7 and needs git on PATH. It has three modes.

Line endings: the patch does not depend on them. Each built file keeps the
line endings of its shipped file, and no result depends on the machine's
git configuration.

**Default: rebuild.**

1. Read the running version from `herdr-app --version`.
2. In a fresh temporary folder named `my-sheet-side`, copy the shipped
   `mods/sheet-side` byte for byte. Rewrite its self-references
   (`mod: "sheet-side"` and `mods/sheet-side/`) to `my-sheet-side`. Add
   `cloned_from: {name: "sheet-side", version}` to its `mod.json`.
3. Apply the patch, all or nothing. If it does not apply, stop with exit
   code 1. Print git's message, which names the file and hunk, and the
   section of this spec that covers that file.
4. Build `my-main.json` in the temporary folder: the shipped `main.json`
   with every `"mod": "sheet-side"` changed to `"mod": "my-sheet-side"` and
   `cloned_from: {name: "main", version}` added. If no reference was found,
   exit 1.
5. Run `herdr-app check` on the built mod. If it fails, print its output
   and exit 1.
6. Only now change the Herdr home: move the current `mods/my-sheet-side` to
   `adjustments/previous-build/`, replacing what is there, move the build
   into `mods/my-sheet-side`, and write `layouts/my-main.json`. Print the
   version and that it finished.

A failure in steps 1 to 5 leaves the Herdr home unchanged. An empty or
missing patch means no adjustments: the build is the renamed shipped mod.

**`-Port`: start a hand port after a failed rebuild.** Same as the default,
but the hunks that apply are applied, each failed hunk is written to a
`.rej` file next to its file, and the check is not run. Step 6 runs, so the
port happens live and the replaced build is kept as in the default. It exits
0 and lists the `.rej` files.

**`-Save`: write the patch from the live build.** Builds steps 1 and 2 in a
temporary folder and writes the difference between it and
`mods/my-sheet-side` to `sheet-side.patch`, leaving out `jsconfig.json` and
`*.d.ts`. It refuses if `mods/my-sheet-side` was built for another version
than the running one, or if any `.rej` file is left.

### Adjustment: Claude sub-agent rows (`agents.js`)

The 0.1.18 decisions in `subagent-rows-spec.md` stay, adapted to the new
sidebar:

- A record becomes a row when its `app` is `claude-code`, its id matches
  `^a[0-9a-f]{16}$` and its `state` is `working` or `blocked`. A terminal's
  records are ignored when the terminal is not live, or when its
  `foreground` is present and is not `claude` or `claude.exe`, ignoring
  case. A missing `foreground` shows the records; a missing `records` shows
  none.
- The rows sit under their session, after its `hc run` helpers, ordered by
  id. The tree lines join across both kinds. A helper that is itself a
  Claude session gets its Claude sub-agents under it the same way.
- A row shows the record's title, or its id if it has none, with the
  session's program icon and the record's status mark. Long titles are
  truncated. Its element id is unique, also when the session is listed
  twice (pinned and nested). It is never highlighted as selected.
- Clicking a row does what clicking its session's helper row does: focus
  its pane if the session is listed, else peek at it.
- For urgency, the fold control and its count, and the forced unfold of a
  blocked one, Claude sub-agent rows count as helpers of their top-level
  row. The fold choice is the shipped one, saved per agent.
- A session with Claude sub-agents is not hidden from the top level because
  of them.
- A sub-agent that starts or finishes is reflected within 5 seconds while
  the window is visible, without a timer. If live updates miss that, the
  build stops for a decision.

### Adjustment: git line under the space name (`spaces.js`)

- The git info the shipped row shows after the name (repo · branch ↑n ↓n,
  with the shipped rules for what is left out) shows on its own line under
  the name instead. It starts where the name starts, in every mark style
  and for worktrees. It uses the row's width and is truncated, with the
  shipped tooltip.
- A row with git info is 16 px taller. A row with nothing to show stays one
  line.
- The name uses the row's full width and is truncated.
- The rail is unchanged.

### Adjustment: stale build warning (`main.js`)

- When the `top` copy of `my-sheet-side` starts, it compares the
  `cloned_from.version` in its `mod.json` with `updates().app.version`. If
  they differ, it posts one warning: "Sidebar adjustments are out of date:
  built for Herdr <x>, running <y>. Ask an agent to rebase them
  (~/.config/herdr-app/AGENTS.local.md)." The full path lets an agent in
  any folder find the notes. It does nothing during `herdr-app check`, and
  nothing if either version is unknown.

### `AGENTS.local.md`

States, briefly:

- The shown layout is `my-main`, built with `my-sheet-side` from the
  shipped `main` and `sheet-side` plus `adjustments/sheet-side.patch`. Both
  are build output.
- After a Herdr update, or when the warning shows: run
  `pwsh adjustments/rebase.ps1`.
- If the patch fails: run `-Port`, port each `.rej` by hand following
  `adjustments/SPEC.md`, delete the `.rej` files, check, then run `-Save`.
- To change an adjustment: edit `mods/my-sheet-side`, check, then `-Save`.
- A run keeps the build it replaced in `adjustments/previous-build/`, for
  edits that were never saved with `-Save`.
- `layouts/my-main.json` is never edited by hand.
- If the stale build breaks the window: `ctrl-shift-l` switches to `main`.

### Retiring the 0.1.18 clones

- Once `my-main` runs on `my-sheet-side` without errors, `mods/my-agents`,
  `mods/my-spaces`, `data/my-agents` and `data/my-spaces` are deleted. The
  agent ages restart.

## Gaps without a rule

- Herdr renames `sheet-side` or stops using it in `main`. The rebuild fails
  loudly (missing folder or no reference) and the adjustments are ported by
  hand.
- A future self-reference in `sheet-side` in another form than the two
  rewritten ones would open the shipped mod's popup, which still works.
- Claude changing its record format hides the rows until the patch is
  updated, as before.

## Built and tested on 0.1.21 (2026-12-11)

Passed:

- Rebuild installs both files; `herdr-app check` passes; `herdr-app status`
  shows `my-main` with no errors.
- A second rebuild changes neither output. `-Save` on an unedited build
  reproduces the patch byte for byte.
- A patch with a changed context line: exit 1, names `agents.js:77` and the
  Claude sub-agent rows section, home unchanged. A patch that applies but
  fails the check: exit 1 with the check's error, home unchanged.
- `-Port` installs and leaves `agents.js.rej`. `-Save` refuses while a `.rej`
  is left, and when `mod.json` names another version.
- A Claude sub-agent's row showed under its session with icon, spinner, tree
  line and fold control; the session kept its own row. The row was gone at the
  next look after the sub-agent finished. A background command got no row.
- The git line starts under the name with `space_marks` color and letter.
- With `mod.json` set to 0.1.20, the warning showed once.
- Switching to `main` shows the shipped sidebar; switching back works.

Not tested in the window:

- Clicking a sub-agent row and the folded count. Both use the shipped helper
  code unchanged, with the session as the target.
- A blocked sub-agent: none could be produced.
- The git line for an emoji-named space and a worktree. They take the same
  code branches as the dot and letter rows tested (24 and 27 px), and the
  worktree indent (44 px) is the 0.1.18 one.
