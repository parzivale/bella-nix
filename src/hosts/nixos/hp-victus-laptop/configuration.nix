{ inputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  path = ./ssh_host_ed25519_key.pub;
  key = if builtins.pathExists path then builtins.readFile path else "";
  user = config.constants.username;
in
{
  networking.hostName = "hp-victus-laptop";

  imports = with inputs.self.modules.nixos; [
    system
    secrets
    home-manager
    cli
    deployer
    deployable
    desktop
    blender
    # GPU + monitor control
    nvidia
    ddcutil
    # gaming
    discord
    osu
    steam
    sober
    flightcore
    # system
    zswap
    use-arm-builders
  ];

  age.rekey.hostPubkey = lib.mkIf (key != "") key;

  swapDevices = [
    {
      device = "/persistent/swapfile";
      size = 24576;
      priority = 1;
    }
  ]; # 24GB

  nix.settings.extra-platforms = [ "i686-linux" ];

  btop.gpu.nvidia = true;

  services.xserver.xkb.layout = "us";

  system.stateVersion = "25.05";
  home-manager.users.${user} = {
    home.stateVersion = "25.11";
    # programs.niri.settings.xwayland-satellite.enable = false;

    # The display is on the NVIDIA card, but the AMD iGPU is boot_vga, so niri renders there by
    # default and copies every frame across. Pin rendering to the NVIDIA card, by PCI path
    # (renderD* numbers can change between boots).
    programs.niri.settings.debug.render-drm-device = "/dev/dri/by-path/pci-0000:01:00.0-render";
  };
}
