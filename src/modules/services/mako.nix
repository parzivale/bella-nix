{ inputs, ... }:
let
  settings = {
    default-timeout = 5000;
    border-radius = 8;
    margin = "10";
    padding = "12";
    icon-path = "/run/current-system/sw/share/icons/Papirus-Dark";
  };
in
{
  flake.modules.homeManager.mako = _: {
    services.mako = {
      enable = true;
      inherit settings;
    };
  };

  flake.modules.nixos.mako =
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ inputs.self.modules.nixos.home-manager ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.mako ];
    };

  flake.modules.harmonix.mako =
    {
      config,
      pkgs,
      ...
    }:
    let
      user = config.constants.username;
    in
    {
      imports = [
        inputs.self.modules.harmonix.home-manager
        inputs.self.modules.harmonix.user-services
      ];

      # home-manager's mako module writes the configuration file; its user service is inert
      # here, so the daemon is supervised in the session instead.
      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.mako ];

      providers.services.users.${user}.units.mako = {
        description = "notification daemon";

        type.service = {
          command = "${pkgs.mako}/bin/mako";

          # Ready once it owns its bus name, not when forked: poweralertd notifies right away and
          # times out if nothing owns the name. `gdbus wait` blocks until it does, giving up
          # after 10s.
          readiness = [
            {
              waitFor.check.command = "${pkgs.glib.bin}/bin/gdbus wait --session --timeout 10 org.freedesktop.Notifications";
            }
          ];
        };
      };
    };
}
