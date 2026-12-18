#!/usr/bin/env bash
# Waybar module: is a Mind chat mid-turn? Polls Mind's /api/replying once a
# second and prints a JSON line only when the state changes. Classes:
#   working  a turn is running (pulses)
#   asking   a turn waits on a prompt in the page
#   idle     nothing running
# The Mind m is drawn by waybar's CSS as the module background, so the text
# is a single space to keep the module shown. Prints an empty text (module
# hidden) while Mind is not running.
set -uo pipefail

URL="http://127.0.0.1:${MIND_PORT:-4747}/api/replying"
last=""

while :; do
  if r=$(curl -sf -m 1 "$URL"); then
    line=$(jq -c '
      length as $n
      | ([.[] | select(.state == "asking")] | length) as $ask
      | {
          text: " ",
          tooltip: (if $n == 0 then "Mind: idle"
            else [.[] | "\(.state): \(.title)"] | join("\n") end),
          class: (if $ask > 0 then "asking"
            elif $n > 0 then "working" else "idle" end)
        }' <<<"$r")
  else
    line='{"text":""}'
  fi
  if [ "$line" != "$last" ]; then
    printf '%s\n' "$line"
    last=$line
  fi
  sleep 1
done
