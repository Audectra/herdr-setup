# Installing the modified sidebar

Steps for a coding agent that sets this up on somebody's machine. They can be
run again at any time: what is already there stays as it is.

- **Herdr home**: the folder in `HERDR_APP_HOME`, else `~/.config/herdr-app`.
- **Claude folder**: the folder in `CLAUDE_CONFIG_DIR`, else `~/.claude`.

## The person's own files

`settings.json` and `CLAUDE.md` in the Claude folder and `AGENTS.local.md` in
the Herdr home belong to the person. The request to install is not yet their OK
to edit these. For each one:

1. Read it first. A missing file is created, also only after the OK.
2. Leave a part that is already there. If its wording differs from the one
   here, show the difference and offer the change.
3. Show the exact edit and wait for their OK. You can show several edits
   together, but they can refuse each one.
4. Add only that edit and keep everything else in the file.

Do not edit a `settings.json` that is not valid JSON. Tell the person instead.

## Install

### 1. Prerequisites

Name everything that is missing and stop there:

- Herdr is running: `herdr-app status`.
- Git, with `user.name` and `user.email` set, because an update commits. On
  Windows this is Git for Windows, whose `bash` runs the hooks.
- PowerShell 7: `pwsh --version`.

This has been tried on Windows only. On another system, say so and ask before
you go on.

If `herdr-app --version` is older than `cloned_from.version` in
`mods/my-sheet-side/mod.json`, ask the person to update Herdr first.

### 2. Checkout and script

The checkout stays on the machine, since every Herdr update needs it. Clone to
a folder that is not temporary, or use the clone that is there:

- Clean and on `main`: run `git pull --no-rebase`. Herdr updates leave commits
  of their own on `main`, so a fast-forward is often impossible. On a clash, run
  `git merge --abort` and tell the person.
- Uncommitted changes or another branch: ask the person before you do anything
  with it.

Then run `pwsh ./install.ps1` in the checkout.

- If it says to run `update.ps1`, run that. If that reports a clash, follow "A
  new Herdr version" in `AGENTS.md`.
- If it names files edited in the Herdr home, show them to the person. On a
  first install they are files of their own that have the same names. `-Force`
  overwrites them for good, so use it only when the person says so.

### 3. Layout

Note the `layout` that `herdr-app status` shows, for the uninstall. Tell the
person that their window is about to change and that `ctrl-shift-l` switches
layouts, then run:

```
herdr-app do layout.switch my-main
```

### 4. Hooks

Steps 4 and 5 make the progress bars work and need Claude Code. Without it, skip
both and say that no bars will show.

Add these to `settings.json` in the Claude folder, each entry to the array of
its event. A hook whose command holds `my-sheet-side/progress.sh` is already
there. If the Herdr home is not `~/.config/herdr-app`, put its path, with forward
slashes, into the four commands.

```json
"hooks": {
  "PreToolUse": [{ "matcher": "Bash|PowerShell", "hooks": [
    { "type": "command", "if": "Bash(echo progress *)", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" },
    { "type": "command", "if": "PowerShell(echo progress *)", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" }] }],
  "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" }] }],
  "SubagentStop": [{ "hooks": [{ "type": "command", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" }] }]
}
```

### 5. Reporting rule

Add this to `CLAUDE.md` in the Claude folder. A rule that asks for
`echo progress` is already there.

```markdown
## Progress

My sidebar shows how far each agent is and what it is doing, from what the
agent reports.

- For work you expect to take three or more steps, run
  `echo progress 0/<steps> <step>` when you start and
  `echo progress <finished>/<steps> <step>` after each finished step, in Bash
  or PowerShell and in exactly this form: a hook reads the command. The number
  of steps may change on the way.
- `<step>` names the step you start now, in two to five plain words without
  quotes or punctuation, which would break the command:
  `echo progress 3/7 run the tests`. After the last step, leave it out.
- Put it in front of your next command
  (`echo progress 3/7 run the tests; <command>`) or send it beside other tool
  calls, so that it costs no turn of its own.
- A sub-agent reports its own work the same way. Without a shell tool,
  report nothing.
```

### 6. Pointer to the notes

Add this to `AGENTS.local.md` in the Herdr home. A text that names
`mods/my-sheet-side/README.md` is already there.

```markdown
## Modified sidebar

`mods/my-sheet-side/` and `layouts/my-main.json` are installed from a git
repository. Before you change them, or after a Herdr update, read
`mods/my-sheet-side/README.md` in this folder.
```

Earlier versions of this repository installed the whole file, titled "This
machine's Herdr setup". Offer to replace that text with the pointer. Compare it
with `git log -p --follow -- mods/my-sheet-side/README.md` and keep what the
person added.

### 7. Verify

`herdr-app status` shows the layout `my-main` and no errors.

Then check a bar. Hooks and rule reach only new sessions, so this one cannot
show it. If `HC_TERMINAL_ID` is set, you run in a Herdr terminal and can start
one. Start it in your own folder, which Claude Code already trusts, and never as
`claude -p`, which reports nothing:

```
hc run --bg --no-notify --name bar-check claude "Run this one command: echo progress 1/3; sleep 45"
```

- After about 20 seconds, `hc get bar-check --json` shows the label `progress`.
  If not, `hc read bar-check` shows whether it waits at a prompt.
- While it works, `herdr-app shot` saves a picture. The row `bar-check` under
  your own has a thin line, one third filled. The sidebar must be wide and your
  row unfolded.
- End it: `hc kill bar-check`, then `hc rm bar-check`.

Outside Herdr, ask the person to open Claude Code in Herdr, give it that same
task and look for the line under its row.

Tell the person what was installed, what they refused and what you could not
check.

## Uninstall

In this order, since the hooks and the layout use the mod's files:

1. Switch to the layout shown before the install, or to `main`:
   `herdr-app do layout.switch main`.
2. Remove the hooks, the reporting rule and the pointer, under the rules for the
   person's own files above. Remove a file only if it then holds nothing else
   and the person agrees.
3. Delete `mods/my-sheet-side` and `layouts/my-main.json` from the Herdr home.
4. Leave the checkout. Delete it only if the person asks for that, after you
   named any uncommitted or unpushed work in it.
