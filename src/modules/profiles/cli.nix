{ inputs, ... }:
let
  # The same names for both classes; each module publishes both.
  programs = [
    "lazygit"
    "yazi"
    "git"
    "nh"
    "ssh"
    "helix"
    "starship"
    "nushell"
    "btop"
    "tldr"
  ];

  from = class: map (name: inputs.self.modules.${class}.${name}) programs;
in
{
  flake.modules.nixos.cli.imports = from "nixos";
  flake.modules.harmonix.cli.imports = from "harmonix";
}
