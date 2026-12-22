# This machine's Herdr setup

The shown layout is `my-main`. It is Herdr's `main` with the sidebar swapped for
`my-sheet-side`, which is Herdr's `sheet-side` plus personal adjustments:

- Claude Code's own sub-agents show as rows under their session in the Agents list.
- A space's git info (repo · branch ↑↓) sits on its own line under the space name.
- A warning shows when the sidebar was built for another Herdr version.

Both `mods/my-sheet-side` and `layouts/my-main.json` are build output of
`adjustments/rebase.ps1`, made from the shipped `sheet-side` and `main` plus
`adjustments/sheet-side.patch`. What each adjustment must do is in
`adjustments/SPEC.md`.

## After a Herdr update, or when the out-of-date warning shows

```
pwsh adjustments/rebase.ps1
```

It either rebuilds both files or exits 1 without changing anything, naming the
file, hunk and adjustment that no longer applies. In that case:

1. `pwsh adjustments/rebase.ps1 -Port` installs the build with what applies and
   leaves a `.rej` file next to each file with a hunk that didn't.
2. Port each `.rej` by hand into `mods/my-sheet-side`, following its adjustment
   in `adjustments/SPEC.md`, then delete the `.rej`.
3. `herdr-app check mods/my-sheet-side` and try it in the app.
4. `pwsh adjustments/rebase.ps1 -Save` writes the patch from the build.

## After a rebuild, check in the app

A patch can apply cleanly while Herdr changed underneath it. After every rebuild:

- `herdr-app status` shows `my-main` and no errors.
- Claude sub-agent rows: start a sub-agent from a Claude session in Herdr (an
  agent that takes a few seconds). Its row shows under the session with a
  spinner (`herdr-app shot`), and is gone within 5 seconds of it finishing.
  `hc get <terminal> --json` shows what Claude reports in `records`.
- A background command started by Claude (`run_in_background`) has a record but
  gets no row.
- Git line: on a screenshot, a space on a non-main branch shows repo · branch on
  a second line, starting under the name. To check letter marks, add
  `"layouts": {"my-main": {"space_marks": "letter"}}` to `settings.json`, take a
  screenshot, and put the file back byte for byte.
- If something no longer works, fix it in `mods/my-sheet-side` following
  `adjustments/SPEC.md`, then `-Save`.

## Changing an adjustment

Edit `mods/my-sheet-side`, check it, then run `rebase.ps1 -Save`. An edit that
is not saved is replaced by the next rebuild; the replaced build is kept in
`adjustments/previous-build/` until the run after.

Never edit `layouts/my-main.json` by hand: every rebuild regenerates it. Clicks
live in `layouts/.state`, option choices in `settings.json`.

## If the window breaks

`ctrl-shift-l` switches layouts; `main` is Herdr's own sidebar without the
adjustments.
