{ pkgs, ... }:
let
  smartctl = "${pkgs.smartmontools}/bin/smartctl";
  jq = "${pkgs.jq}/bin/jq";

  # SMART needs root, so this runs as a system service and leaves one
  # world-readable JSON file per drive for the AGS System popover.
  collect = pkgs.writeShellScript "disk-health-collect" ''
    set -u
    out=/run/disk-health
    mkdir -p "$out"
    chmod 0755 "$out"
    ${smartctl} --scan -j \
      | ${jq} -r '.devices[] | "\(.name) \(.type)"' \
      | while read -r dev type; do
          name=$(basename "$dev")
          tmp=$(mktemp "$out/.$name.XXXXXX")
          # Nonzero exit bits flag disk problems; the JSON still prints.
          ${smartctl} -j -a -d "$type" "$dev" > "$tmp" || true
          chmod 0644 "$tmp"
          mv "$tmp" "$out/$name.json"
        done
  '';
in
{
  environment.systemPackages = [ pkgs.smartmontools ];

  systemd.services.disk-health = {
    description = "Save SMART readings for the AGS System popover";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = collect;
    };
  };

  systemd.timers.disk-health = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "30min";
    };
  };
}
