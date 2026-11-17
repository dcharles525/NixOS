#!/usr/bin/env bash
#
# Waybar workspace button N (custom/wsN).
#
# Stands in for the built-in hyprland/workspaces module. Waybar 0.15.0
# sends "dispatch workspace N" on click, which the Hyprland Lua config
# rejects, so clicks did nothing. Each button runs this script in
# continuous mode: print the state once, then again on every Hyprland
# event that can change it.
#
#   waybar-ws.sh N        stream JSON for workspace N
#   waybar-ws.sh N go     focus workspace N

n="$1"

if [ "$2" = "go" ]; then
  exec hyprctl dispatch "hl.dsp.focus({ workspace = \"$n\" })"
fi

state() {
  local active exists
  active=$(hyprctl activeworkspace -j | jq '.id')
  exists=$(hyprctl workspaces -j | jq --argjson n "$n" \
    'any(.[]; .id == $n)')
  if [ "$active" = "$n" ]; then
    printf '{"text":"%s","class":"active"}\n' "$n"
  elif [ "$exists" = "true" ]; then
    printf '{"text":"%s","class":"occupied"}\n' "$n"
  else
    # Empty text hides the module, like the built-in one hid
    # workspaces that do not exist.
    printf '{"text":""}\n'
  fi
}

state
sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
socat -U - "UNIX-CONNECT:$sock" | while read -r line; do
  case "$line" in
    workspace\>\>* | focusedmon\>\>* | createworkspace\>\>* | \
      destroyworkspace\>\>* | moveworkspace\>\>*)
      state
      ;;
  esac
done
