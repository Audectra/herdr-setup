# AGENTS.md

A modified sidebar for the Herdr app, with the scripts that install it. The
Herdr home, `~/.config/herdr-app`, gets it installed; its own `AGENTS.md` and
`.d.ts` files document how mods and layouts work.

To install or uninstall it on somebody's machine, follow `docs/install.md`. The
rest of this file is for changing it.

- `mods/my-sheet-side/` is Herdr's `sheet-side` with the modifications.
  `docs/adjustments.md` says what each must do: keep it true with every change.
  Its `README.md` is the notes an agent finds in the Herdr home.
- `layouts/my-main.json` is not here: `install.ps1` generates it from Herdr's
  `main.json`.

## Making a change

1. Edit the source here, on a branch of its own.
2. `pwsh install.ps1` puts the working tree into the running window, committed
   or not. It checks the mod first.
3. Look at the result: `herdr-app status`, `herdr-app shot`.

If it stops because a file was edited in the Herdr home, look at that edit
before using `-Force`, which discards it.

After changing a script, run
`pwsh -NoProfile -c "Import-Module Pester -MinimumVersion 5.0; Invoke-Pester tests"`.

## A new Herdr version

`shipped` holds Herdr's untouched sidebar, one commit per version. Only
`update.ps1` commits there. It runs on `main`, merges `shipped` and installs.

- On a clash, resolve it so that `docs/adjustments.md` still holds, commit, and
  run `install.ps1`.
- A change's branch gets the new version by merging `main` after the update.
- Then go through "Checking in the app" in `docs/adjustments.md`.
