{ inputs, ... }:
{
  flake.modules.homeManager.poweralertd =
    { config, pkgs, ... }:
    {
      systemd.user.services.poweralertd = {
        Unit = {
          Description = "UPower-powered power alerter";
          After = [
            "graphical-session.target"
            "mako.service"
          ];
          PartOf = "graphical-session.target";
        };
        Service = {
          ExecStart = "${pkgs.poweralertd}/bin/poweralertd";
          Restart = "on-failure";
          RestartSec = 1;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };

  flake.modules.nixos.poweralertd =
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ inputs.self.modules.nixos.home-manager ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.poweralertd ];
    };

  # No home-manager: its module is only a systemd unit. poweralertd needs the session bus and a
  # notification daemon, so it runs in the session and requires mako.
  flake.modules.harmonix.poweralertd =
    { config, pkgs, ... }:
    {
      imports = [
        inputs.self.modules.harmonix.user-services
        # required below, so it must exist
        inputs.self.modules.harmonix.mako
      ];

      providers.services.users.${config.constants.username}.units.poweralertd = {
        description = "UPower-powered power alerter";
        type.service.command = "${pkgs.poweralertd}/bin/poweralertd";

        # mako is in the same user tree
        requires = [ "mako" ];
      };
    };
}
