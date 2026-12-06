{ inputs }:
{
  config,
  lib,
  pkgs,
  modules,
  ...
}:
let
  path = ./ssh_host_ed25519_key.pub;
  key = if builtins.pathExists path then builtins.readFile path else "";
  user = config.constants.username;
in
{
  networking.hostName = "Cerberus";

  imports =
    (with inputs.self.modules.finix; [
      system
      secrets
      home-manager
      disko
      zswap
      remote-builder
      use-arm-builders
      deployer
      deployable
      desktop
      cli
      steam
      bolt-launcher
      mangohud
      networkmanager
      ntpdate
      obs
      lact
      flightcore
      r8126
      # linuxPackages_cachyos below
      chaotic
    ])
    ++ [
      # rtkit, below. A finix module rather than one of ours, so it is named from finix's
      # registry the way the macbook names binfmt and sinit.
      modules.rtkit
    ];

  # realtime scheduling for pipewire and anything else that asks rtkit for it. The macbook gets
  # this through asahi's `security.rtkit.enable`, which the apple-silicon shim forwards here;
  # Cerberus has nothing that would, so it says so itself.
  services.rtkit.enable = true;

  # What pid 1 is. The nixos Cerberus has no equivalent line because the answer
  # there is never in question.
  finit.enable = true;

  # Stock, so it comes from chaotic-nyx's cache rather than being compiled here.
  boot.kernelPackages = pkgs.linuxPackages_cachyos;

  # `size` has no counterpart: nixos creates the swapfile when told how big, and
  # finix only mounts one that is already there. Which it is - /persistent
  # survives the tmpfs root, so the 40G file the nixos Cerberus made is still on
  # the disk this boots from. zswap sits in front of it as the compressed tier.
  swapDevices = [
    {
      device = "/persistent/swapfile";
      priority = 1;
    }
  ];

  # `system.stateVersion` has no counterpart: finix has no such option, there
  # being no decade of nixos option renames behind it to opt out of. The
  # home-manager one stays, being home-manager's own.
  home-manager.users.${user}.home.stateVersion = "25.11";

  btop.gpu.amd = true;

  # gaming rig: don't let powertop's auto-tune (ASPM/USB/SATA power saving) fight
  # for latency. `powerManagement.powertop` over there; finix keeps it under
  # `services` with tlp and thermald.
  services.powertop.enable = lib.mkForce false;

  age.rekey.hostPubkey = lib.mkIf (key != "") key;
}
