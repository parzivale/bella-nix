{ lib, ... }:
{
  flake.modules.homeManager.niri =
    { pkgs, osConfig, ... }:
    let
      image = osConfig.constants.bg_img;
      blurred-image = pkgs.runCommand "blurred-wallpaper.png" { } ''
        ${pkgs.imagemagick}/bin/magick "${image}" -blur 0x8 $out
      '';
    in
    {
      programs.niri.settings = {
        layer-rules = [
          {
            matches = [ { namespace = "awww-daemonoverview$"; } ];
            place-within-backdrop = true;
          }
        ];
      };
      systemd.user.services = {
        awww = {
          Unit = {
            After = [
              "graphical-session.target"
              "niri.service"
            ];
            PartOf = [ "graphical-session.target" ];
          };
          Service = {
            Environment = [ "PATH=${pkgs.awww}/bin:/run/current-system/sw/bin" ];
            ExecStart = "${pkgs.awww}/bin/awww-daemon";
            ExecStartPost = "${pkgs.bash}/bin/bash -c 'while ! ${pkgs.awww}/bin/awww query 2>/dev/null; do sleep 0.1; done; ${pkgs.awww}/bin/awww img -t none ${image}'";
            Restart = "on-failure";
          };
          Install.WantedBy = [ "graphical-session.target" ];
        };

        awww-overview = {
          Unit = {
            Description = "awww overview daemon";
            After = [
              "graphical-session.target"
              "niri.service"
            ];
            PartOf = [ "graphical-session.target" ];
          };
          Service = {
            Environment = [ "PATH=${pkgs.awww}/bin:/run/current-system/sw/bin" ];
            ExecStart = "${pkgs.awww}/bin/awww-daemon -n overview";
            ExecStartPost = "${pkgs.bash}/bin/bash -c 'while ! ${pkgs.awww}/bin/awww query -n overview 2>/dev/null; do sleep 0.1; done; ${pkgs.awww}/bin/awww img -t none -n overview ${blurred-image}'";
            Restart = "on-failure";
          };
          Install.WantedBy = [ "graphical-session.target" ];
        };
      };
    };

  # The two daemons as session units. A unit has one command, so each is a script that sets the
  # image, then execs the daemon. Killing it brings the wallpaper back when the supervisor
  # restarts it; the contract has no restart command.
  flake.modules.harmonix.niri =
    { pkgs, config, ... }:
    let
      image = config.constants.bg_img;

      blurred-image = pkgs.runCommand "blurred-wallpaper.png" { } ''
        ${pkgs.imagemagick}/bin/magick "${image}" -blur 0x8 $out
      '';

      # `-n <name>` picks the awww instance. The wait is needed: `awww img` fails before the
      # daemon answers.
      daemon =
        { name, wallpaper }:
        pkgs.writeShellScript "awww-${name}" ''
          set -eu

          # Quoted on assignment and unquoted on use, deliberately: the value is two
          # words when there is one at all, and nothing when there is not.
          instance="${lib.optionalString (name != "background") "-n ${name}"}"

          (
            until ${pkgs.awww}/bin/awww query $instance > /dev/null 2>&1; do
              ${pkgs.coreutils}/bin/sleep 0.1
            done
            exec ${pkgs.awww}/bin/awww img -t none $instance ${wallpaper}
          ) &

          # awww on the daemon's PATH: it redraws by running `sh -c "exec awww img ..."` when an
          # output is reconfigured, e.g. on resume
          export PATH=${pkgs.awww}/bin:$PATH

          exec ${pkgs.awww}/bin/awww-daemon $instance
        '';
    in
    {
      providers.services.users.${config.constants.username}.units = {
        awww = {
          description = "wallpaper daemon";
          type.service.command = toString (daemon {
            name = "background";
            wallpaper = image;
          });
        };

        awww-overview = {
          description = "wallpaper daemon for the overview backdrop";
          type.service.command = toString (daemon {
            name = "overview";
            wallpaper = blurred-image;
          });
        };
      };
    };
}
