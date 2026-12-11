#!/usr/bin/env bash
# Status line for Claude Code: subscription usage of the 5-hour and 7-day
# windows. Reads the session JSON on stdin. Prints nothing when rate_limits
# is absent (API-key sessions), so the line stays empty there.

input=$(cat)

# Rounded used percentages; empty when the window is not reported
five=$(jq -r '.rate_limits.five_hour.used_percentage // empty | round' <<<"$input" 2>/dev/null)
seven=$(jq -r '.rate_limits.seven_day.used_percentage // empty | round' <<<"$input" 2>/dev/null)

out=""
[[ -n $five ]] && out="5h ${five}%"
[[ -n $seven ]] && out="${out:+$out }7d ${seven}%"

printf '%s' "$out"
