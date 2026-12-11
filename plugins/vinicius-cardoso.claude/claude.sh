#!/usr/bin/env bash
# Prints one JSON line: Claude plan limits and today's stats, read from the
# file Omarchy's agents widget keeps fresh, plus the Claude Code sessions
# running in a terminal right now.
usage="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/agents/usage/claude.json"

limits='null'
if [[ -r "$usage" ]]; then
  limits=$(jq -c '{
      plan: (.tierLabel // "" | tostring | .[0:40]),
      windows: [(.limits // [])[] | select(.percent != null) | {
        label: (.label // "" | tostring | .[0:40]),
        percent: (.percent | tonumber? // 0),
        resetsAt: (.resetsAt // "" | tostring | .[0:40])
      }][0:4],
      stale: (.limitsStale == true),
      updatedAt: (.updatedAt // "" | tostring | .[0:40]),
      note: ((.usageStatusText // "") | tostring | .[0:160]),
      todayPrompts: (.todayPrompts | tonumber? // 0),
      todayTokens: (.todayTotalTokens | tonumber? // 0)
    }' "$usage" 2>/dev/null || echo null)
fi

# Interactive sessions only: a terminal attached, which leaves out helpers
# such as the Chrome native host.
sessions=()
for pid in $(pgrep -x claude); do
  tty=$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')
  [[ -z "$tty" || "$tty" == "?" ]] && continue
  cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null) || continue
  [[ "$cwd" == "$HOME" ]] && name="~" || name="${cwd##*/}"
  secs=$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')
  sessions+=("$(jq -cn --arg n "${name:0:60}" --argjson s "${secs:-0}" '{name: $n, seconds: $s}')")
done

printf '%s\n' "${sessions[@]}" | jq -cs --argjson limits "$limits" \
  '{limits: $limits, sessions: map(select(. != null)) | sort_by(.seconds)}'
