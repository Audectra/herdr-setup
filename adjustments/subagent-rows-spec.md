# Spec: Claude sub-agents in the Agents list

## Goal

See at a glance which sub-agents every Claude Code session is running, in the
existing Agents list. They join the tree that already shows sub-agents started
with `hc run`.

## Verified facts

Checked on 2026-11-28 on Windows with herdr-app 0.1.18 and herdr-core 0.1.22.

- The shipped `agents` mod builds its tree from `terminals()[i].parent`.
  Claude's own sub-agents run inside Claude's process and have no terminal, so
  they are not in that tree.
- A live test mod read `records` and `foreground` (`name`, `pid`) from
  `terminals()`. `records` is an object keyed by id, `{}` when empty. These two
  fields are not described in `herdr.d.ts`.
- The core schema calls `records` "Other 7501 records by id". Each has a
  required `state` (idle, working, done, blocked or error) and may have `app`,
  `title`, `msg`, `kind` and `progress`. There is no record type field.
- Running sub-agents were present with `app: "claude-code"`, a title and
  `state: "working"`. Finished ones were absent. No other state was observed.
- A background shell command also appeared as a record (`b84ahfmf8`), with
  its script as the title.
- All 376 sub-agent ids saved on this computer when counted match
  `^a[0-9a-f]{16}$`. The format is undocumented. All 376 have spawn depth 1.
- `records` changed between successive `hc get` calls as sub-agents started
  and finished.
- In every sample of the two terminals running Claude, `foreground.name` was
  `claude.exe`, including while Claude ran commands. On the two where Claude
  had exited it was `pwsh.exe`, with no records.
- The core manual says status does not clear on shell return on Windows or in
  PowerShell on Unix, and that a return to a nested shell is not detected. It
  does not say what happens to `records`.
- Shipped mods and layouts are replaced on every start. Clones are kept and
  never updated. `mod.clone` rewrites the mod's own overlay names.
- In the shipped mod, only top-level rows have a fold control. Its count, its
  color and the row's urgency cover the whole subtree. Folds are kept in
  memory per session and are not cleared when the children are gone. A pinned
  nested agent also keeps a row of its own.
- The displayed order is published with `setAgentOrder`, which `alt-up` and
  `alt-down` follow.
- `keys.json` has no `layout:` section. The sort choice is in shared state
  under `agents.sort`; the current choice is grouped by space. Status-change
  times are in the mod's own `localStorage`.

## Assumptions

- The mod re-renders when only `records` changes. `terminals()` is documented
  as live, but the live test saw no change while it was open. The limit under
  "Updates" applies if this is wrong.
- `records` could outlive a Claude crash.
- `mod.clone` may not copy the mod's `localStorage`.
- A remote machine's terminals carry the same fields.

## Decisions confirmed by the user

1. Show sub-agents as rows in the Agents list, using herdr-core data.
2. Show running sub-agents only; finished ones disappear. Records in state
   `working` and `blocked` get a row. `done`, `error` and `idle` do not.
3. Clicking a sub-agent goes to its session's pane.
4. Show sub-agents only, not background commands. If Claude changes the id
   format, the rows disappear until the mod is updated.
5. Clone the agents mod and the main layout, accepting that the clones do not
   receive Herdr updates.
6. If live updates do not work, the maximum delay is 5 seconds.
7. A folded session stays folded when its sub-agents finish and new ones start.
8. The status-change times may reset once in the clone. They are not carried
   over.

## Requirements

### Scope

- Clone the `agents` mod as `my-agents` and the `main` layout as `my-main`.
  The agents block in `my-main` uses `my-agents`.
- `my-main` becomes the shown layout. `main`, the other layouts and all
  shipped mods stay unchanged.

### Which records become rows

- A record becomes a row when its `app` is `claude-code`, its id matches
  `^a[0-9a-f]{16}$` and its `state` is `working` or `blocked`.
- A terminal's records are ignored when the terminal is not live, or when its
  `foreground` is present and is not Claude. Claude means a `foreground.name`
  of `claude` or `claude.exe`, ignoring case. `program`, `report` and `status`
  are never used for this, because they can be stale.
- If `foreground` is missing, the records are shown. If `records` is missing,
  the list looks as it does today.

### Rows

- A row shows the record's title, or its id if it has none, with the session's
  program icon and the record's status. Long titles are truncated.
- Rows sit directly under their session, flat, after its `hc run` sub-agents.
  The tree lines join across both kinds. If an `hc run` sub-agent is itself a
  Claude session, its Claude sub-agents sit under it in the same way.
- Rows keep their relative order when others come or go.
- A pinned nested session shows its Claude sub-agents under both of its rows,
  as it does its `hc run` sub-agents. Every displayed Claude sub-agent row has
  a unique element id.
- A sub-agent row is never highlighted as the selected agent.

### Click

- Clicking a row focuses its session's pane. If the session is an `hc run`
  sub-agent without a pane, it opens a peek at that session.

### Status, sorting and folding

- The session's own status icon does not change.
- Urgency, the fold control, its count and its color belong to the top-level
  listed row and cover all its descendants of both kinds. A top-level session
  whose only sub-agents are Claude's gets the fold control too. Nested
  sessions get none.
- In priority view, the most urgent descendant raises the top-level row.
  Claude sub-agents are not `agent.next` / `agent.prev` stops. Session order
  for those commands still follows the displayed list.
- Sessions start unfolded. A fold survives a period without sub-agents, until
  the mod restarts. There is no row limit; the list scrolls.
- The narrow sidebar shows no sub-agent rows, as today.

### Updates

- A sub-agent that starts or finishes is reflected within 5 seconds while the
  window is visible.
- Live updates are tested first, with no faster timer. If they meet the limit,
  no timer is added. If not, the mod redraws every 5 seconds, only while the
  window is visible and a Claude session is working or has sub-agent rows. It
  starts no processes for this.

## Known limits

- Leftover records may reappear if a new Claude starts in the same terminal.
  Whether its start clears them is unknown.
- The filter covers sub-agent rows only. The session's own row can still be
  stale.
- Rows are hidden while Herdr reports another program as the foreground, such
  as an editor opened from Claude (untested).
- Only the native `claude.exe` was observed. Where Claude runs under another
  process name, such as a Node-based install or a wrapper, its rows are
  hidden. Linux, macOS and remote machines are unverified.
- A failed sub-agent disappears in the same way as a finished one.

## Out of scope

- History, models, timing, transcripts and opening a sub-agent's conversation.
- Background commands, and sub-agents of programs other than Claude Code.
- The status bar count, notifications and sounds.

## Going back

Switching to `main` restores the shipped list. Deleting the two clones then
removes the visible change. Herdr's own bookkeeping may remain: the name in
`seen.json`, layout clicks and the clone's mod data. The shipped mod's
status-change times are not updated while `my-main` is shown.

## Done when

- `herdr-app check` passes for `my-agents`, and `herdr-app status` shows
  `my-main` with no errors.
- In the running app, a session's rows match its `records` entries that pass
  the filter, and a background command gets no row.
- A sub-agent that starts and one that finishes are each reflected within 5
  seconds without user input. The report says whether live updates were enough
  or the timer was needed.
- Clicking a row focuses the right session. Folding shows the right count, and
  a fold survives a period without sub-agents.
- Priority view, the narrow sidebar and the cloned sort menu work as specified.
- `hc run` sub-agents still nest, open and fold as before.
- Switching to `main` shows the shipped list, and switching back to `my-main`
  shows the rows again.
- States, leftover records and setups that cannot be produced on this machine
  are reported as untested.
