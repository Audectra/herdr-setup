#!/usr/bin/env bash
# Claude Code hook: stores what an agent reports with "echo progress <n>/<m> <step>" as a label on
# its terminal, where agents.js reads it. Always silent and exit 0: a hook's output can reach the
# agent, and a failing hook can block it.
input=$(cat)

# A `claude -p` started inside a session inherits that session's terminal, but is not its agent.
[[ -n $HC_TERMINAL_ID && $CLAUDE_CODE_ENTRYPOINT == cli ]] || exit 0

# Quotes inside a JSON string are escaped, so these match only the hook's own fields.
field() { [[ $input =~ \"$1\":\"([^\"]*)\" ]] && printf %s "${BASH_REMATCH[1]}"; }
agent=$(field agent_id)

case $(field hook_event_name) in
  PreToolUse)
    # The greedy prefix finds the last report of a command that holds several.
    # The step's name ends with the shell command, or at the JSON escape of a line break or quote.
    report=".*echo progress ([0-9]+/[0-9]+)( +[^;&|<>'\"\\]*)?"
    [[ $input =~ $report ]] || exit 0
    read -r report <<<"${BASH_REMATCH[1]}${BASH_REMATCH[2]}"
    label="progress${agent:+.$agent}=$report" ;;
  UserPromptSubmit)
    # Sub-agent results and hc's notes on helpers arrive as prompts too; the work goes on.
    [[ $input =~ \"prompt\":\"\<(task-notification|agent-message|hc)[\>\ ] ]] && exit 0
    label="progress=" ;;
  SubagentStop)
    [[ -n $agent ]] || exit 0
    label="progress.$agent=" ;;
  *) exit 0 ;;
esac

hc label "$HC_TERMINAL_ID" "$label" >/dev/null 2>&1
exit 0
