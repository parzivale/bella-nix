{ inputs }:
{
  config,
  lib,
  ...
}:
let
  path = ./ssh_host_ed25519_key.pub;
  key = if builtins.pathExists path then builtins.readFile path else "";
  user = config.constants.username;
in
{
  networking.hostName = "embla";

  imports = with inputs.self.modules.nixos; [
    system
    secrets
    home-manager
    cli
    server
    disko
    # services
    grocy
    matrix
    kanidm
    router
    postgres
    monitoring
    hookshot
    jev-bot
  ];

  system.stateVersion = "25.11";
  home-manager.users.${user}.home.stateVersion = "25.11";

  services.tailscale = {
    extraUpFlags = [ "--advertise-exit-node" ];
    useRoutingFeatures = "server";
  };

  hardware.facter.reportPath = ./facter.json;
  age.rekey.hostPubkey = lib.mkIf (key != "") key;

  nixpkgs.overlays = [
    (final: prev: {
      # Upstream targets x86-64-v2, which the Xeon E5420 lacks (mas-cli dies with SIGILL).
      # RUSTFLAGS overrides the config file's rustflags.
      matrix-authentication-service = prev.matrix-authentication-service.overrideAttrs (_old: {
        RUSTFLAGS = "-C target-cpu=x86-64";
      });
    })
  ];

  services.getty.autologinUser = user;
}
