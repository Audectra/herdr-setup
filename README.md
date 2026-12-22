# herdr-setup

A modified sidebar for the [Herdr desktop app](https://github.com/herdrdev/herdr-app),
with scripts that install it and carry it over to new Herdr versions.

It is a copy of Herdr's own `sheet-side` mod that adds:

- **Claude Code sub-agents** as rows under their session in the agents list.
- **Progress bars** on working agents, from what each agent reports.
- **A git line** (repo · branch ↑n ↓n) under the space name.
- **A warning** when the sidebar was built for another Herdr version.

[docs/adjustments.md](docs/adjustments.md) describes each one in detail.

This is a personal setup, used on Windows, and not an official Herdr project.

## Install

Needs the Herdr desktop app, Git and PowerShell 7.

```powershell
git clone https://github.com/Audectra/herdr-setup.git
cd herdr-setup
git branch shipped origin/shipped
pwsh ./install.ps1
```

Then switch to the layout `my-main` with `ctrl-shift-l`.

- If it says the sidebar is built for another Herdr version, run
  `pwsh ./update.ps1` instead.
- It also installs `AGENTS.local.md`, notes for agents, into
  `~/.config/herdr-app`. If you already have that file, it stops. `-Force`
  overwrites it and any other installed file you edited, so save yours first.

### Progress bars

These need two more things, which the script does not set up:

- the Claude Code hooks from
  [docs/adjustments.md](docs/adjustments.md#progress-bars-agentsjs-progresssh)
  in `~/.claude/settings.json`; they need `bash`
- a rule in `~/.claude/CLAUDE.md` that asks agents to run
  `echo progress <finished>/<steps>` as they work

## After a Herdr update

On `main`, with nothing uncommitted:

```powershell
pwsh ./update.ps1
```

It commits Herdr's new sidebar to the local branch `shipped`, merges that into
`main` and installs the result. If the two clash, resolve the files it names,
commit and run `install.ps1`.

## Tests

Needs Pester 5.

```powershell
pwsh -NoProfile -c "Import-Module Pester -MinimumVersion 5.0; Invoke-Pester tests"
```

## License

[Apache License 2.0](LICENSE). `mods/my-sheet-side` is a modified copy of
`sheet-side` from the Herdr desktop app, which is under the same license.
