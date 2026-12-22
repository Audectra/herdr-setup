# This machine's Herdr setup

The shown layout is `my-main`: Herdr's `main` with the sidebar swapped for
`my-sheet-side`, a modified copy of Herdr's `sheet-side`. It adds:

- Claude Code's own sub-agents as rows under their session in the Agents list.
- A thin progress bar on each working agent's row, from what the agent reports
  with `echo progress <n>/<m>`. The rule for it is in `~/.claude/CLAUDE.md`, the
  hooks in `~/.claude/settings.json`; neither is in the repository.
- A space's git info (repo · branch ↑↓) on its own line under the space name.
- A warning when the sidebar was built for another Herdr version.

## Changing any of it, or these notes

The source is the git repository `{{checkout}}`. Its
`AGENTS.md` says how to work there. These three are installed from it, so make
every change there, never here:

- `mods/my-sheet-side/`
- `layouts/my-main.json`
- `AGENTS.local.md`, this file

`settings.json` and `keys.json` are not in the repository: edit them here.

## After a Herdr update, or when the out-of-date warning shows

```
pwsh "{{checkout}}\update.ps1"
```

It installs the new version with the modifications, or says what to do next.

## If the window breaks

`ctrl-shift-l` switches layouts; `main` is Herdr's own sidebar without the
modifications.
