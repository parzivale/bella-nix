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
    (with inputs.self.modules.harmonix; [
      system
      # device and session managers
      udev
      elogind
      secrets
      home-manager
      disko
      zswap
      remote-builder
      use-arm-builders
      deployer
      deployable
      desktop
      blender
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
      # rtkit, below; a harmonix module
      modules.rtkit

      # finit as the init, selected below; harmonix no longer loads it by default
      modules.finit
    ];

  # realtime scheduling for pipewire and anything else that asks rtkit
  services.rtkit.enable = true;

  init.finit.enable = true;

  # Stock, so it comes from chaotic-nyx's cache rather than being compiled here.
  boot.kernelPackages = pkgs.linuxPackages_cachyos;

  # harmonix mounts an existing swapfile and does not create one. zswap sits in front of it.
  swapDevices = [
    {
      device = "/persistent/swapfile";
      priority = 1;
    }
  ];

  # harmonix has no `system.stateVersion`; this one is home-manager's
  home-manager.users.${user}.home.stateVersion = "25.11";

  btop.gpu.amd = true;

  # a gaming machine: powertop's auto-tune would trade latency for power
  services.powertop.enable = lib.mkForce false;

  age.rekey.hostPubkey = lib.mkIf (key != "") key;
}
