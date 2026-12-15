{ inputs, ... }:
{
  # NetworkManager for every interface, with wpa_supplicant for wifi, instead of iwd and dhcpcd:
  # one owner per interface, which nmcli and applets talk to.
  flake.modules.finix.networkmanager =
    { modules, ... }:
    {
      imports = [
        modules.networkmanager
        inputs.self.modules.finix.wpa_supplicant
      ];

      services.networkmanager.enable = true;

      # NetworkManager runs its own DHCP on wired interfaces
      services.dhcpcd.enable = false;

      # NetworkManager hands DNS to resolvconf when it is on. `network` enables it too; set here so
      # this module works alone.
      programs.resolvconf.enable = true;

      # saved connections, secrets included, and state between boots. iwd's saved networks do not
      # carry over.
      state.preserve.directories = [
        "/etc/NetworkManager/system-connections"
        "/var/lib/NetworkManager"
      ];
      state.preserve.units = [ "network-manager" ];
    };
}
