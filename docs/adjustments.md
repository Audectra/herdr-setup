# What the modifications do

The rules each modification of Herdr's `sheet-side` must keep, also after a
merge with a new Herdr version. Everything they do not name behaves as in the
shipped sidebar.

## Claude sub-agent rows (`agents.js`)

Shows the sub-agents each Claude Code session is running as rows under the
session, in the tree that already holds helpers started with `hc run`. They
run inside Claude's process and have no terminal, so the shipped tree misses
them.

Which records become rows:

- Claude reports sub-agents and background commands alike, as `records` of
  its terminal in `terminals()`; only the id tells them apart. A record
  becomes a row when its `app` is `claude-code`, its id matches
  `^a[0-9a-f]{16}$` and its `state` is `working` or `blocked`. A finished
  sub-agent's record is removed. Background commands get no row.
- A terminal's records are ignored when the terminal is not live, or when its
  `foreground` is present and its `name` is not `claude` or `claude.exe`,
  ignoring case. `program`, `report` and `status` are never used for this:
  they can still name Claude after it has exited.
- A missing `foreground` shows the records; a missing `records` shows none.

Rows:

- They sit flat under their session, after its `hc run` helpers, ordered by
  id, so they keep their order when others come or go. The tree lines join
  across both kinds. A helper that is itself a Claude session gets its
  sub-agents under it the same way.
- A row shows the record's title, or its id if it has none, with the
  session's program icon and the record's status mark. Long titles are
  truncated.
- Its element id is unique, also when the session is listed twice (pinned
  and nested). It is never highlighted as selected.
- The narrow rail shows none. There is no row limit; the list scrolls.

Click: a row does what its session's helper row does. It focuses the
session's pane if the session is listed, else peeks at it.

Status, order and folding:

- The session's own status mark does not change.
- For urgency, the fold control with its count and color, and the forced
  unfold of a blocked one, the rows count as helpers of their top-level row,
  which covers all its descendants of both kinds. A session whose only
  helpers are Claude's gets the fold control too; nested sessions get none.
- The fold choice is the shipped one: saved per agent across restarts, kept
  while a session has no sub-agents, and started by the layout's `helpers`
  option.
- A session is not hidden from the top level because of its sub-agents. They
  are no `agent.next` / `agent.prev` stops.

Updates: a sub-agent that starts or finishes shows within 5 seconds while the
window is visible, without a timer. `terminals()` re-renders the mod when only
`records` changes.

## Progress bars (`agents.js`, `progress.sh`)

Shows how far an agent is, wherever it has said so. An agent reports by running
`echo progress <finished>/<steps>` in Bash or PowerShell, as a rule in the
user's `~/.claude/CLAUDE.md` asks for work of three or more steps.

`progress.sh`, a Claude Code hook, turns the report into a label on the
session's terminal:

- `PreToolUse` with a report sets `progress`, or `progress.<agent id>` when a
  sub-agent runs it, so agents that report at once do not overwrite each other.
  The agent id is the id of the sub-agent's record.
- `UserPromptSubmit` removes `progress`, but not when the prompt is a sub-agent's
  result (`<task-notification>`, `<agent-message>`) or a note from `hc` on a
  helper (`<hc>`). `SubagentStop` removes the sub-agent's label.
- It does nothing outside Herdr, or when `CLAUDE_CODE_ENTRYPOINT` is not `cli`:
  a `claude -p` started in a session inherits its terminal.
- It always exits 0 and prints nothing.

The bar:

- A 2 px line at the bottom of the row, from where the title starts to the right
  padding, filled to finished/steps in the color of the row's status. Row height
  and title width do not change.
- It shows only while the agent is working or blocked, and only for a label
  `<n>/<m>` with at least one step. More finished than steps is a full line.
  Without a bar the row is as it was.
- An agent's row and an `hc run` helper's use `progress` of their own terminal,
  a Claude sub-agent's row uses its own label on the session's terminal.
- The row's tooltip ends with "3 of 7 steps". A folded session shows only its
  own bar, the narrow rail none.

No bar: agents without a shell tool, Explore and Plan sub-agents (they start
without `CLAUDE.md`), `claude -p`, and agents other than Claude Code.

The hooks are not installed by `install.ps1`. `~/.claude/settings.json` holds:

```json
"hooks": {
  "PreToolUse": [{ "matcher": "Bash|PowerShell", "hooks": [
    { "type": "command", "if": "Bash(echo progress *)", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" },
    { "type": "command", "if": "PowerShell(echo progress *)", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" }] }],
  "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" }] }],
  "SubagentStop": [{ "hooks": [{ "type": "command", "command": "bash ~/.config/herdr-app/mods/my-sheet-side/progress.sh" }] }]
}
```

## Git line under the space name (`spaces.js`)

- The git info the shipped row shows after the name (repo · branch ↑n ↓n,
  with the shipped rules for what is left out) shows on its own line under
  the name. It starts where the name starts, in every mark style and for
  worktrees. It uses the row's width and is truncated, with the shipped
  tooltip.
- A row with git info is 16 px taller. A row with nothing to show stays one
  line.
- The name uses the row's full width and is truncated.
- The rail is unchanged.

## Stale build warning (`main.js`)

- When the `top` copy starts, it compares `cloned_from.version` in its
  `mod.json` with `updates().app.version`. If they differ, it posts one
  warning: "Sidebar adjustments are out of date: built for Herdr <x>, running
  <y>. Ask an agent to rebase them (~/.config/herdr-app/AGENTS.local.md)."
  The full path lets an agent in any folder find the notes.
- It does nothing during `herdr-app check`, and nothing if either version is
  unknown.

## Checking in the app

A merge can be clean while Herdr changed underneath it. After every update:

- `herdr-app status` shows `my-main` and no errors.
- Sub-agent rows: start a sub-agent that takes a few seconds from a Claude
  session in Herdr. Its row shows under the session with a spinner
  (`herdr-app shot`), and is gone within 5 seconds of it finishing.
  `hc get <terminal> --json` shows what Claude reports in `records`. If Claude
  changed the id format, the rows are missing.
- A background command started by Claude has a record but gets no row.
- Progress bars: `hc label <terminal> progress=3/7` on a working agent draws a bar
  within 5 seconds; `hc label <terminal> progress=` removes it. Then ask a Claude
  session to run `echo progress 1/3`: `hc get <terminal> --json` shows the label.
- Git line: a space on a non-main branch shows repo · branch on a second line,
  starting under the name. To check letter marks, add
  `"layouts": {"my-main": {"space_marks": "letter"}}` to `settings.json`, take
  a screenshot, and put the file back byte for byte.
