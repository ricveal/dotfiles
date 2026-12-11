#!/usr/bin/env bash
# Tests for config/claude/statusline.sh: usage percentages from Claude Code's stdin JSON.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

STATUSLINE="$REPO/config/claude/statusline.sh"

# Subscriber payload: both windows present, fractional values
SUBSCRIBER='{"rate_limits":{"five_hour":{"used_percentage":23.5,"resets_at":1},"seven_day":{"used_percentage":41.2,"resets_at":2}}}'
# API-key payload: no rate_limits object at all
API_KEY='{"model":{"id":"x"}}'

assert_eq "5h 24% 7d 41%" "$(echo "$SUBSCRIBER" | bash "$STATUSLINE")" "subscriber shows both windows rounded"
assert_eq "" "$(echo "$API_KEY" | bash "$STATUSLINE")" "no rate_limits prints nothing"
assert_eq "" "$(echo '' | bash "$STATUSLINE")" "empty input prints nothing"

exit "$FAILURES"
