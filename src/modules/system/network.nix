{
  flake.modules.nixos.network = {
    networking.useDHCP = false;
    networking.dhcpcd.enable = false;

    systemd.network.enable = true;
    systemd.network.wait-online.anyInterface = true;
    systemd.network.networks."10-networkd" = {
      matchConfig.Name = "en* eth* wl*";
      networkConfig.DHCP = "yes";
    };
  };

  # DHCP on wired and wireless interfaces through dhcpcd, as networkd does on nixos. iwd handles
  # its own wireless interfaces.
  flake.modules.harmonix.network =
    { lib, modules, ... }:
    {
      imports = [ modules.dhcpcd ];

      # Both clients hand DNS to resolvconf; iwd only uses it when this is on.
      programs.resolvconf.enable = true;

      services.dhcpcd = {
        # a default, so a host whose interfaces belong to NetworkManager can turn it off
        enable = lib.mkDefault true;

        # iwd configures wireless interfaces itself, so dhcpcd leaves them alone (as networkd
        # does on nixos)
        settings.denyinterfaces = [ "wl*" ];
      };
    };
}
