_: {
  flake.modules.nixos.iwd = {
    networking.wireless.iwd = {
      enable = true;
      settings = {
        # nixpkgs keeps upstream's default (false); iwd configures the link here
        General.EnableNetworkConfiguration = true;
        Network.NameResolvingService = "systemd";
      };
    };

    # Prevent networkd from competing with iwd for IP config on wireless interfaces
    systemd.network.networks."05-wireless-iwd" = {
      matchConfig.Name = "wl*";
      networkConfig = {
        DHCP = "no";
        LinkLocalAddressing = "no";
        IPv6AcceptRA = "no";
      };
    };

    state.preserve.directories = [
      "/var/lib/iwd"
    ];
  };

  flake.modules.finix.iwd =
    { modules, ... }:
    {
      # iwd is not in finix's base set
      imports = [ modules.iwd ];

      # finix's module turns on `General.EnableNetworkConfiguration` by default
      services.iwd.enable = true;

      # iwd uses resolvconf for DNS when it is on; without a resolver, connections get no DNS
      programs.resolvconf.enable = true;

      # dhcpcd is kept off wireless interfaces in the network module, as networkd is on nixos

      state.preserve.directories = [
        "/var/lib/iwd"
      ];
      state.preserve.units = [ "iwd" ];
    };
}
