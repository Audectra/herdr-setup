# The modified sidebar

The layout `my-main` is Herdr's `main` with the sidebar swapped for
`my-sheet-side`, a modified copy of Herdr's `sheet-side`. It adds:

- Claude Code's own sub-agents as rows under their session in the Agents list.
- A thin progress bar on each working agent's row, from what the agent reports
  with `echo progress <n>/<m> <step>`. It needs a rule in Claude Code's `CLAUDE.md` and
  hooks in its `settings.json`; `docs/install.md` in the repository below holds
  both.
- What a working agent is doing (its step or tool call) on a line under the space
  name in the Agents list, and its title when it does not work.
- A space's git info (repo · branch ↑↓) on its own line under the space name.
- A warning when the sidebar was built for another Herdr version.

## Changing any of it, or these notes

The source is the git repository `{{checkout}}`. Its
`AGENTS.md` says how to work there. These two are installed from it, so make
every change there, never in the Herdr home:

- `mods/my-sheet-side/`, with this file
- `layouts/my-main.json`

The Herdr home's `settings.json`, `keys.json` and `AGENTS.local.md` are the
person's own and not in the repository: edit them in the Herdr home.

## After a Herdr update, or when the out-of-date warning shows

```
pwsh "{{checkout}}/update.ps1"
```

It installs the new version with the modifications, or says what to do next.

## If the window breaks

`ctrl-shift-l` switches layouts; `main` is Herdr's own sidebar without the
modifications.
