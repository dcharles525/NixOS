{ lib, pkgs, ... }:
let
  # MGX palette, generated from llm-skills/interfaces/design/tokens.css.
  palettes = import ./mgx.nix;

  # One ink on one ground: accent is the ink, and the chrome layers
  # (mantle, crust) stay on the ground so the sidebar does not read as a
  # separate panel. Raised surfaces carry hover and selection.
  theme = mgx: ''
    [colors]
    base = "#${mgx.bg}"
    mantle = "#${mgx.bg}"
    crust = "#${mgx.bg}"
    surface = "#${mgx.bgRaised}"
    # Breadcrumb text for every segment but the last, so it has to read
    # as text, not as a border.
    overlay = "#${mgx.inkDim}"
    text = "#${mgx.ink}"
    subtext = "#${mgx.inkDim}"
    muted = "#${mgx.inkFaint}"
    accent = "#${mgx.ink}"
    success = "#${mgx.ok}"
    warning = "#${mgx.warn}"
    error = "#${mgx.alert}"

    [terminal]
    # 0-7 normal, 8-15 bright, same mapping as ghostty.nix.
    palette = [
        "#${mgx.bgRaised}", "#${mgx.alert}", "#${mgx.ok}", "#${mgx.warn}",
        "#${mgx.info}", "#${mgx.cat3}", "#${mgx.cat2}", "#${mgx.inkDim}",
        "#${mgx.inkFaint}", "#${mgx.alert}", "#${mgx.ok}", "#${mgx.warn}",
        "#${mgx.info}", "#${mgx.cat3}", "#${mgx.cat2}", "#${mgx.ink}",
    ]
  '';

  # hyprfm rewrites config.toml whenever a setting changes in the app, so
  # it cannot be a read-only store symlink. Seed it once, then only pin
  # the MGX keys on each switch and leave everything else to the app.
  pinned = {
    theme = ''"mgx-dark"'';
    dark_theme = ''"mgx-dark"'';
    light_theme = ''"mgx-light"'';
    font_family = ''"Chivo Mono"'';
    radius_small = "0";
    radius_medium = "0";
    radius_large = "0";
    # 1.0 is the most transparent, 0.0 opaque (Theme.qml containerColor).
    transparency_level = "0.9";
  };

  seed = ''
    [general]
    theme = ${pinned.theme}
    dark_theme = ${pinned.dark_theme}
    light_theme = ${pinned.light_theme}
    font_family = ${pinned.font_family}

    [appearance]
    radius_small = 0
    radius_medium = 0
    radius_large = 0
    transparency_level = ${pinned.transparency_level}
  '';

  sedArgs = lib.concatStringsSep " " (lib.mapAttrsToList
    (k: v: "-e 's|^${k} = .*|${k} = ${v}|'")
    pinned);
in
{
  # Optional tools hyprfm's startup check looks for. Its gvfs check only
  # searches /usr paths, so it flags gvfs as missing on NixOS even though
  # services.gvfs works; that warning is safe to dismiss.
  home.packages = with pkgs; [
    ffmpeg # video thumbnails, ffprobe metadata
    exiftool # image metadata panel
    rclone # cloud storage mounts
  ];

  xdg.configFile."hyprfm/themes/mgx-dark.toml".text = theme palettes.dark;
  xdg.configFile."hyprfm/themes/mgx-light.toml".text = theme palettes.light;

  home.activation.hyprfmConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    cfg="$HOME/.config/hyprfm/config.toml"
    if [ ! -e "$cfg" ]; then
      run mkdir -p "$(dirname "$cfg")"
      run cp ${builtins.toFile "hyprfm-config.toml" seed} "$cfg"
      run chmod 644 "$cfg"
    else
      run sed -i ${sedArgs} "$cfg"
    fi
  '';
}
