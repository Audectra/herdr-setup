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

## What an agent is doing, under the space name (`agents.js`)

The shipped row shows an agent's title after the space name (`· title`). Here a
line of its own under the name shows the first of these that exists:

| Agent | Line |
|---|---|
| working | the step it named in its last progress report; the `report.msg` of its terminal, for Claude Code the last tool call; the title |
| blocked | `report.msg`, which then says what it waits for; the step; the title |
| idle or done | the title, also when its label still holds a step |

- The title shows only where the shipped row has one: on every row with a title
  when sorted by priority, only on pinned ones when grouped by space, where it is
  the other rows' name. Step and `report.msg` show in both orders.
- A message is shown as reported. A new one shows within 5 seconds while the
  window is visible.
- The line starts where the name starts, uses the row's width and is truncated.
- Such a row is 16 px taller. A row with nothing to show stays one line.
- The name has no fixed maximum width, on any agent's row: it is truncated only
  at the controls to its right.
- Machine, fold control, time or pin button and status mark stay on the first
  line. Helper and sub-agent rows and the rail are unchanged.

## Progress bars (`agents.js`, `progress.sh`)

Shows how far an agent is, wherever it has said so. An agent reports by running
`echo progress <finished>/<steps> <step>` in Bash or PowerShell, as a rule in the
user's `~/.claude/CLAUDE.md` asks for work of three or more steps. `<step>` names
the step it starts now and may be missing.

`progress.sh`, a Claude Code hook, turns the report into a label on the
session's terminal:

- `PreToolUse` with a report sets `progress` to `<n>/<m>` or `<n>/<m> <step>`, or `progress.<agent id>` when a
  sub-agent runs it, so agents that report at once do not overwrite each other.
  The agent id is the id of the sub-agent's record.
- The step ends with the shell command: at a line break, a quote, a backslash or
  one of `; & | < >`.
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
  `<n>/<m>`, with or without a step's name, and at least one step. More finished than steps is a full line.
  Without a bar the row is as it was.
- An agent's row and an `hc run` helper's use `progress` of their own terminal,
  a Claude sub-agent's row uses its own label on the session's terminal.
- The row's tooltip ends with "run the tests · 3 of 7 steps", or "3 of 7 steps"
  where no step is named. A folded session shows only its
  own bar, the narrow rail none.

No bar: agents without a shell tool, Explore and Plan sub-agents (they start
without `CLAUDE.md`), `claude -p`, and agents other than Claude Code.

`install.ps1` does not add the rule and the hooks: they go into the person's own
files. [install.md](install.md) holds both.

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
  <y>. Ask an agent to rebase them
  (~/.config/herdr-app/mods/my-sheet-side/README.md)." The full path lets an agent in any folder find the notes.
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
- Line under the space name: a working Claude session shows its tool call there,
  another one within 5 seconds of the next call. `hc label <terminal>
  "progress=3/7 run the tests"` shows the step instead, and the bar does not touch
  it. At a permission prompt it says what it waits for, idle its title. If Herdr
  or Claude renamed `report.msg`, a working agent shows its title.
- Git line: a space on a non-main branch shows repo · branch on a second line,
  starting under the name. To check letter marks, add
  `"layouts": {"my-main": {"space_marks": "letter"}}` to `settings.json`, take
  a screenshot, and put the file back byte for byte.
