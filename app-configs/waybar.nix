{ config, pkgs, host, ... }:
let
  # MGX palette, generated from llm-skills/interfaces/design/tokens.css.
  mgx = (import ./mgx.nix).dark;
  atm = (import ./mgx.nix).atmosphere;
  wsNums = [ 1 2 3 4 5 6 7 8 9 ];
  wsScript = "${config.home.homeDirectory}/NixOS/scripts/waybar-ws.sh";
  wsIds = sel: builtins.concatStringsSep ",\n      "
    (map (n: "#custom-ws${toString n}${sel}") wsNums);
in
{
  programs.waybar = {
    enable = true;
    # Run under systemd so a crash restarts the bar. waybar 0.15.0's mpris
    # module segfaults in playerctl's properties-changed callback when a
    # player appears (2026-10-09), and the old Hyprland exec_cmd left no bar.
    systemd.enable = true;
    settings = {
      mainBar = {
        layer = "top";
        position = "top";
        height = 43;
        spacing = 4;
        modules-left = [
          "group/workspaces"
        ];
        modules-center = [
          "hyprland/window"
        ];
        modules-right = [
          "mpris"
          "pulseaudio"
          "custom/mic"
          "network"
          "bluetooth"
          # One "computer" module; CPU/RAM/GPU/disk/temp live in the AGS
          # System popover so laptops are not crammed.
          "cpu"
          "battery"
        ] ++ (if host != "desktop" then [ "custom/power-profile" ] else []) ++ [
          "custom/mind"
          "clock"
        ] ++ (if host == "ktop" || host == "laptop" then [ "custom/mirror" ] else []) ++ [
          "custom/suspend"
          "custom/poweroff"
        ];

        # Waybar 0.15.0's hyprland/workspaces clicks send the old
        # "dispatch workspace N", which the Lua config rejects. Nine
        # custom buttons in a group (no gaps, like the old module) run
        # scripts/waybar-ws.sh instead. Drop once Waybar speaks Lua.
        "group/workspaces" = {
          orientation = "horizontal";
          modules = map (n: "custom/ws${toString n}") wsNums;
        };
      } // builtins.listToAttrs (map (n: {
        name = "custom/ws${toString n}";
        value = {
          exec = "${wsScript} ${toString n}";
          return-type = "json";
          format = "{}";
          tooltip = false;
          on-click = "${wsScript} ${toString n} go";
        };
      }) wsNums) // {
        "mpris" = {
          # Browser media (YouTube, SoundCloud, Spotify web) all speak MPRIS
          # via the browser's dbus integration. Firefox needs
          # media.hardwaremediakeys.enabled = true in about:config to expose.
          # `interval` unset → signal-based updates (cheap, no polling loop).
          # No-player state: leave the slot empty rather than showing an
          # awkward stray icon — reduces bar clutter when nothing's playing.
          format = "{player_icon} {dynamic}";
          format-paused = "{status_icon} {dynamic}";
          format-stopped = "";
          ignored-players = [ ];
          # All Nerd Font PUA glyphs on purpose: the Unicode ▶/⏸/⏹ fall
          # back to different fonts (DejaVu, Noto Sans Symbols 2) with
          # different line heights, so the bar grew/shrank on state change.
          player-icons = {
            default = "";
            firefox = "";
            chromium = "";
            spotify = "";
            mpv = "";
          };
          status-icons = {
            playing = "";
            paused = "";
            stopped = "";
          };
          max-length = 60;
          dynamic-order = [ "title" "artist" ];
          dynamic-separator = " · ";
          on-click = "playerctl play-pause";
          on-click-right = "playerctl next";
          on-click-middle = "playerctl previous";
          on-scroll-up = "playerctl next";
          on-scroll-down = "playerctl previous";
          tooltip-format = "{status} — {player}\n{title}\n{artist}";
        };

        "pulseaudio" = {
          format = "{icon} {volume}%";
          format-bluetooth = "{icon} {volume}%";
          format-muted = " Muted";
          format-bluetooth-muted = " Muted";
          format-icons = {
            headphone = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = ["" "" ""];
          };
          # Click opens the AGS Media popover (audio + MPRIS combined);
          # right-click keeps pwvucontrol as the "advanced" fallback for
          # per-app routing and profile switching.
          on-click = "ags request 'toggle media'";
          on-click-right = "${pkgs.pwvucontrol}/bin/pwvucontrol";
          on-click-middle = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        };

        "custom/mic" = {
          exec = "${config.home.homeDirectory}/NixOS/scripts/mic-ctl.sh status";
          interval = 2;
          format = "{}";
          tooltip = false;
          on-click = "${config.home.homeDirectory}/NixOS/scripts/rofi-sound-picker.sh source";
          on-click-middle = "${config.home.homeDirectory}/NixOS/scripts/mic-ctl.sh mute";
          on-scroll-up = "${config.home.homeDirectory}/NixOS/scripts/mic-ctl.sh vol-up";
          on-scroll-down = "${config.home.homeDirectory}/NixOS/scripts/mic-ctl.sh vol-down";
        };

        "network" = {
          format-wifi = "󰖩 {essid} ({signalStrength}%)";
          format-ethernet = "Ethernet ";
          tooltip-format = "{ifname} via {gwaddr} ";
          format-linked = "{ifname} (No IP) ";
          format-disconnected = "Disconnected ⚠";
          on-click = "ags request 'toggle wifi'";
          on-click-right = "${pkgs.iwgtk}/bin/iwgtk";
        };
        "bluetooth" = {
          format = " {status}";
          format-connected = " {device_alias}";
          format-connected-battery = " {device_alias} {device_battery_percentage}%";
          tooltip-format = "{controller_alias}\t{controller_address}\n\n{num_connections} connected";
          tooltip-format-connected = "{controller_alias}\t{controller_address}\n\n{num_connections} connected\n\n{device_enumerate}";
          tooltip-format-enumerate-connected = "{device_alias}\t{device_address}";
          tooltip-format-enumerate-connected-battery = "{device_alias}\t{device_address}\t{device_battery_percentage}%";
          on-click = "ags request 'toggle bluetooth'";
          on-click-right = "${pkgs.overskride}/bin/overskride";
        };
        "cpu" = {
            format = "󰟀 {usage}%";
            on-click = "ags request 'toggle system'";
        };
        "battery" = {
            bat = "BAT0";
            adapter = "AC";
            states = {
              warning = 30;
              critical = 15;
            };
            format = "{icon} {capacity}%";
            format-full = "{icon} {capacity}%";
            format-charging =  " {capacity}%";
            format-plugged = " {capacity}%";
            on-click = "ags request 'toggle battery'";
            format-icons = ["" "" "" "" ""];
        };
        "clock" = {
          format = "{:%H:%M | %e %B}";
          tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
          format-alt = "{:%Y-%m-%d}";
        };
        "custom/suspend" = {
          format = "󰤄";
          # Desktop uses hibernate — s2idle keeps fans/RGB lit and S3 hard-freezes
          # on this NVIDIA box (3x confirmed). Ktop stays on plain suspend since
          # its LUKS-encrypted swap makes hibernate unreliable.
          tooltip-format = if host == "desktop" then "Hibernate" else "Sleeply Time";
          on-click = "loginctl lock-session && sleep 1 && systemctl ${if host == "desktop" then "hibernate" else "suspend"}";
        };
        "custom/poweroff" = {
          format = "󰐥";
          tooltip-format = "Darkness";
          on-click = "exec systemctl poweroff";
        };
        "custom/power-profile" = {
          exec = "${config.home.homeDirectory}/.config/waybar/scripts/power-profile.sh get";
          on-click = "${config.home.homeDirectory}/.config/waybar/scripts/power-profile.sh toggle";
          interval = 1;
          format = "{}";
          tooltip = true;
          tooltip-format = "Power Profile: {}";
        };
        "custom/mirror" = {
          exec = "${config.home.homeDirectory}/.config/waybar/scripts/mirror-toggle.sh get";
          on-click = "${config.home.homeDirectory}/.config/waybar/scripts/mirror-toggle.sh toggle";
          interval = 2;
          format = "{}";
          tooltip = true;
          tooltip-format = "Toggle HDMI mirror mode";
        };
        # Long-running: the script polls Mind and prints on change.
        "custom/mind" = {
          exec = "${config.home.homeDirectory}/NixOS/scripts/mind-status.sh";
          return-type = "json";
          restart-interval = 5;
          format = "{}";
          tooltip = true;
        };
      };
    };
    # MGX: one ink, hairlines, groups as stadium outlines. Corners are
    # square or fully round, nothing in between.
    style = ''
      * {
        font-family: "Chivo Mono", "JetBrainsMono Nerd Font", FontAwesome,
          monospace;
        font-size: 13px;
        font-weight: 500;
        letter-spacing: 0.5px;
        transition: background-color .12s ease-out, color .12s ease-out;
      }

      window#waybar {
        background: transparent;
        color: #${mgx.ink};
        font-family:
          "Chivo Mono",
          SpaceMono Nerd Font,
          feather;
      }

      tooltip {
        background: #${mgx.bg};
        border: 1px solid #${mgx.ink};
        border-radius: 0;
      }
      tooltip label {
        color: #${mgx.ink};
      }

      .modules-left,
      .modules-center,
      .modules-right {
        background: alpha(#${mgx.bg}, ${toString atm.veil});
        border: 1px solid #${mgx.lineStrong};
        margin: 5px 5px;
        border-radius: 999px;
      }

      .modules-left {
        padding: 0;
      }

      .modules-center,
      .modules-right {
        padding: 5px 10px;
      }

      #clock,
      #battery,
      #cpu,
      #disk,
      #backlight,
      #network,
      #bluetooth,
      #pulseaudio,
      #custom-mic,
      #wireplumber,
      #custom-media,
      #tray,
      #mode,
      #idle_inhibitor,
      #scratchpad,
      #power-profiles-daemon,
      #custom-power-profile,
      #language,
      #custom-poweroff,
      #custom-suspend,
      #custom-mirror,
      #custom-mind,
      #mpris,
      #mpd {
        padding: 2px 10px;
        border-radius: 999px;
      }

      /* Icon-only buttons: no label to balance, so half the padding.
         The Mono variant keeps each glyph inside its advance; the
         regular Nerd Font lets them overflow by different amounts. */
      #custom-mirror,
      #custom-suspend,
      #custom-poweroff {
        padding: 2px 6px;
        font-family: "JetBrainsMono Nerd Font Mono";
        font-size: 16px;
      }

      /* Hover inverts: ink ground, black text. */
      #clock:hover,
      #battery:hover,
      #bluetooth:hover,
      #cpu:hover,
      #disk:hover,
      #backlight:hover,
      #network:hover,
      #pulseaudio:hover,
      #custom-mic:hover,
      #wireplumber:hover,
      #custom-media:hover,
      #tray:hover,
      #mode:hover,
      #idle_inhibitor:hover,
      #scratchpad:hover,
      #power-profiles-daemon:hover,
      #custom-power-profile:hover,
      #language:hover,
      #custom-poweroff:hover,
      #custom-suspend:hover,
      #custom-mirror:hover,
      #mpris:hover,
      #mpd:hover {
        background: #${mgx.ink};
        color: #${mgx.bg};
      }

      /* Mind: the m from Mind's icon, dim when idle, pulsing while a
         turn runs, outlined in warn while a turn waits on a prompt. */
      #custom-mind {
        min-width: 20px;
        background-image: url("file://${config.home.homeDirectory}/NixOS/app-configs/waybar/mind-m.png");
        background-size: 20px 11px;
        background-position: center;
        background-repeat: no-repeat;
      }
      /* Not in the shared hover rule: its background shorthand clears
         background-image in GTK. The hover ground is ink, which swallows
         the m's muted hues, so hover swaps in a solid m in the bar's own
         ground color. */
      #custom-mind:hover {
        background-color: #${mgx.ink};
        background-image: url("file://${config.home.homeDirectory}/NixOS/app-configs/waybar/mind-m-hover.png");
        opacity: 1;
      }
      @keyframes mind-pulse {
        from { opacity: 1; }
        to { opacity: 0.25; }
      }
      #custom-mind.idle:not(:hover) {
        opacity: 0.5;
      }
      #custom-mind.working,
      #custom-mind.asking {
        animation-name: mind-pulse;
        animation-duration: 0.9s;
        animation-timing-function: ease-in-out;
        animation-iteration-count: infinite;
        animation-direction: alternate;
      }
      #custom-mind.asking {
        border: 1px solid #${mgx.warn};
      }

      #mpris.playing {
        color: #${mgx.ink};
      }
      #mpris.paused {
        color: #${mgx.inkDim};
      }

      /* Hue is for status only. */
      #battery.warning,
      #cpu.warning {
        color: #${mgx.warn};
      }
      #battery.critical,
      #cpu.critical,
      #network.disconnected,
      #custom-poweroff:hover {
        color: #${mgx.alert};
      }
      #custom-poweroff:hover {
        background: transparent;
      }
      #pulseaudio.muted,
      #bluetooth.off,
      #bluetooth.disabled {
        color: #${mgx.inkFaint};
      }

      ${wsIds ""} {
        background: transparent;
        font-family:
          "Chivo Mono",
          SpaceMono Nerd Font,
          feather;
        font-weight: 500;
        font-size: 11pt;
        color: #${mgx.inkDim};
        border-radius: 999px;
        padding: 0 7px;
        min-width: 20px;
      }

      ${wsIds ".active"} {
        background: #${mgx.ink};
        color: #${mgx.bg};
      }

      ${wsIds ":hover"} {
        color: #${mgx.ink};
        box-shadow: inset 0 0 0 1px #${mgx.ink};
      }

    '';
  };

  home.file.".config/waybar/scripts/mirror-toggle.sh" = {
    text = ''
      #!/usr/bin/env bash

      STATE_FILE="/tmp/hypr-mirror-hdmi"

      # The Lua config rejects `hyprctl keyword`; eval takes Lua and exits
      # non-zero on error, so the state file only moves when Hyprland agreed.
      # hl.monitor merges into the existing rule, so mirror must be cleared
      # explicitly; leaving it out keeps the output mirrored.
      EXTEND='output = "HDMI-A-1", mode = "2560x1440@144",
          position = "-2560x0", scale = 1, mirror = ""'
      MIRROR='output = "HDMI-A-1", mode = "preferred",
          position = "auto", scale = 1, mirror = "eDP-1"'

      toggle() {
          if [ -f "$STATE_FILE" ]; then
              hyprctl eval "hl.monitor({ $EXTEND })" && rm -f "$STATE_FILE"
          else
              hyprctl eval "hl.monitor({ $MIRROR })" && touch "$STATE_FILE"
          fi
      }

      get() {
          if [ -f "$STATE_FILE" ]; then
              echo "󰍺 On"
          else
              echo "󰍺"
          fi
      }

      case "$1" in
          "toggle") toggle ;;
          *) get ;;
      esac
    '';
    executable = true;
  };

  home.file.".config/waybar/scripts/power-profile.sh" = {
    text = ''
      #!/usr/bin/env bash

      # Get current power profile
      get_profile() {
          powerprofilesctl get
      }

      # Get icon based on profile
      get_icon() {
          case "$(get_profile)" in
              "power-saver")
                  echo "󰌪"  # battery icon
                  ;;
              "balanced")
                  echo "󰗑"  # balanced icon
                  ;;
              "performance")
                  echo "󱐋"  # performance icon
                  ;;
              *)
                  echo "󰚥"  # unknown
                  ;;
          esac
      }

      # Toggle to next profile
      toggle_profile() {
          current=$(get_profile)
          case "$current" in
              "power-saver")
                  powerprofilesctl set balanced
                  ;;
              "balanced")
                  powerprofilesctl set performance
                  ;;
              "performance")
                  powerprofilesctl set power-saver
                  ;;
          esac
      }

      # Main logic
      case "$1" in
          "toggle")
              toggle_profile
              ;;
          "get")
              profile=$(get_profile)
              # Capitalize first letter of each word
              capitalized=$(echo "$profile" | sed 's/-/ /g' | sed 's/\b\(.\)/\u\1/g')
              echo "$(get_icon) $capitalized"
              ;;
          *)
              profile=$(get_profile)
              # Capitalize first letter of each word
              capitalized=$(echo "$profile" | sed 's/-/ /g' | sed 's/\b\(.\)/\u\1/g')
              echo "$(get_icon) $capitalized"
              ;;
      esac
    '';
    executable = true;
  };
}
