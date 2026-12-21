{ inputs, ... }:
let
  # The same names for both classes; each module publishes both.
  modules = [
    "localization"
    "stylix"

    # CLI apps that only make sense with a display
    "iamb"
    "direnv"
    "github"

    # compositor + GUI apps
    "niri"
    "wezterm"
    "lazygit"
    "yazi"
    "zen"
    "fuzzel"
    "_1password"
    "claude"
    "autolith"
    "discord-mcp"
    "nixcord"
    "spotify-player"
    "prismlauncher"
    "blender"

    # desktop hardware/services
    "xdg-desktop-portal-termfilepickers"
    "xdg-desktop-portal-screencast"
    "keyring"
    "pipewire"
    "bluetooth"
    "network"
    "mako"
    "swayidle"
    "avahi"
    "printing"
    "boot"
    "kernel"
    "powertop"
  ];

  from = class: map (name: inputs.self.modules.${class}.${name}) modules;
in
{
  flake.modules.nixos.desktop.imports = from "nixos";
  flake.modules.finix.desktop.imports = from "finix";
}
