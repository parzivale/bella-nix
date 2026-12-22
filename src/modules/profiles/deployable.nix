{ inputs, ... }:
let
  # The same names for both classes; each module publishes both.
  modules = [
    "openssh"
    "tailscale"
    "preservation"
    "deploy-user"
  ];

  from = class: map (name: inputs.self.modules.${class}.${name}) modules;
in
{
  flake.modules.nixos.deployable.imports = from "nixos";
  flake.modules.harmonix.deployable.imports = from "harmonix";
}
