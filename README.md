# herdr-setup

A modified sidebar for the [Herdr desktop app](https://github.com/herdrdev/herdr-app),
with scripts that install it and carry it over to new Herdr versions.

It is a copy of Herdr's own `sheet-side` mod that adds:

- **Claude Code sub-agents** as rows under their session in the agents list.
- **Progress bars** on working agents, from what each agent reports.
- **What an agent is doing** on a line under the space name: its step or tool call,
  and its title when it does not work.
- **A git line** (repo · branch ↑n ↓n) under the space name.
- **A warning** when the sidebar was built for another Herdr version.

[docs/adjustments.md](docs/adjustments.md) describes each one in detail.

This is a personal setup, used on Windows, and not an official Herdr project.

## Install

Give your coding agent this prompt:

```
Install the modified Herdr sidebar from https://github.com/Audectra/herdr-setup
on this machine: clone it and follow docs/install.md.
```

It needs the Herdr desktop app, Git and PowerShell 7, and Claude Code for the
progress bars. The agent shows you every edit to your own files and waits for
your OK. [docs/install.md](docs/install.md) also says how to uninstall.

By hand, this installs the sidebar without the progress bars:

```powershell
git clone https://github.com/Audectra/herdr-setup.git
cd herdr-setup
pwsh ./install.ps1
```

Then switch to the layout `my-main` with `ctrl-shift-l`. If the script says that
the sidebar is built for another Herdr version, run `pwsh ./update.ps1` instead.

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
