#!/usr/bin/env bash
# new-window.sh <AppName> — open a new window of <AppName> nested under the
# previous rightmost window, so the root stays [oldest left, right stack]:
# root h_tiles [A, v_tiles [B, C, ...]].
#   before-count 1: plain open (side-by-side is correct; a split would
#                   flip the root to stacked).
#   before-count 2: focus the right window, `split vertical`, then open —
#                   the new window lands below it, forming the stack.
#   before-count 3+: focus the bottom window of the stack, plain open —
#                    the new window appends into the stack container and
#                    the bands rebalance evenly (splitting here would nest
#                    containers and produce 50/25/25 bands).
# Bound to ⌘⇧U/I/O/P via exec-and-forget in aerospace.toml. The split runs
# synchronously before the async open, so the container exists when the
# new window is detected.
set -u

app="${1:?usage: new-window.sh <AppName>}"
ids() { aerospace list-windows --workspace focused --json 2>/dev/null | jq -r '.[]."window-id"'; }

before=$(ids)
before_count=$(printf '%s\n' $before | grep -c . || true)

if [ "$before_count" -ge 2 ]; then
	last=$(printf '%s\n' $before | tail -1)
	aerospace focus --window-id "$last" >/dev/null 2>&1 || true
	if [ "$before_count" -eq 2 ]; then
		aerospace split vertical >/dev/null 2>&1 || true
	fi
fi

if [ "$app" = "Finder" ]; then
	# Finder is a system daemon: `open -n` fails to launch it. Make a new
	# window in the existing instance instead.
	osascript -e 'tell application "Finder" to make new Finder window' >/dev/null 2>&1 || true
else
	open -n -a "$app"
fi