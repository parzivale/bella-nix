# niri is nixpkgs'. niri-flake is used only for its home-manager module (typed settings, actions,
# the stylix target, KDL validation); its packages need a libdisplay-info nixpkgs no longer has.
{ inputs, ... }:
{
  flake.modules.homeManager.niri =
    { config, pkgs, ... }:
    {
      programs.niri = {
        settings = {
          xwayland-satellite = {
            enable = true;
            path = "${pkgs.xwayland-satellite}/bin/xwayland-satellite";
          };

          prefer-no-csd = true;

          screenshot-path = "${config.xdg.userDirs.pictures}/Screenshot from %Y-%m-%d %H-%M-%S.png";

          layout = {
            empty-workspace-above-first = true;
          };

          input = {
            mouse.accel-profile = "flat";
            touchpad.tap = false;

            focus-follows-mouse = {
              enable = true;
              max-scroll-amount = "0%";
            };
            warp-mouse-to-focus = {
              enable = true;
              mode = "center-xy";
            };
          };

          outputs = {
            HDMI-A-1 = {
              variable-refresh-rate = true;
              focus-at-startup = true;
              mode = {
                width = 2560;
                height = 1440;
                refresh = 143.912;
              };
              position = {
                x = 0;
                y = 0;
              };
            };
          };
        };
      };
    };

  flake.modules.nixos.niri =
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
        inputs.niri-flake.nixosModules.niri
        inputs.self.modules.nixos.home-manager
      ];

      services = {
        greetd = {
          enable = true;
          settings.default_session = {
            command = "niri-session";
            inherit user;
          };
        };
        dbus = {
          enable = true;
          implementation = "broker";
        };
      };

      services.getty.autologinUser = user;
      programs.niri = {
        enable = true;
        package = pkgs.niri;
      };

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.niri ];
    };

  flake.modules.harmonix.niri =
    {
      config,
      options,
      pkgs,
      lib,
      modules,
      ...
    }:
    let
      user = config.constants.username;

      # `withSystemd` off: niri's systemd feature puts spawned processes in transient units,
      # which need a systemd manager. On harmonix's default, which builds niri and libinput against
      # the device manager's libudev (libudev-garden under gardendevd); otherwise niri misses
      # hotplugged monitors and input devices.
      niri = options.programs.niri.package.default.override { withSystemd = false; };
    in
    {
      imports = [
        # harmonix's own niri, not niri-flake's nixos module: both declare
        # `programs.niri.enable`, and niri-flake's builds a systemd user session.
        # The settings still come from niri-flake, through its home module below -
        # that half is `xdg.configFile`, which the home-manager port supports.
        modules.niri
        modules.greetd
        # `services.polkit.agent`, below
        modules.polkit
        # libinput enumerates input devices through udev, so a compositor
        # without it has no keyboard. The host picks one.
        inputs.self.modules.harmonix.device-manager
        inputs.self.modules.harmonix.home-manager
        inputs.self.modules.harmonix.user
        # the user's service tree; harmonix's niri session entry starts it through the launcher
        inputs.self.modules.harmonix.user-services
      ];

      programs.niri = {
        enable = true;
        package = niri;
      };

      # tuigreet, offering the installed sessions. harmonix's niri entry goes through the session
      # launcher, which starts the bus, the user's tree and the session's logger. `user` stays
      # harmonix's `greeter`.
      services.greetd = {
        enable = true;
        settings.default_session.command = lib.escapeShellArgs [
          (lib.getExe pkgs.tuigreet)
          "--time"
          "--remember"
          "--remember-session"
          "--sessions"
          "/run/current-system/sw/share/wayland-sessions"
        ];
      };

      # No gettys beside the greeter: they shared its console and mangled typed input. ssh over
      # tailscale is the fallback when the session will not start.
      services.getty.enable = false;

      # The polkit agent, in every user's session tree (harmonix's `services.polkit.agent`).
      # Without one, 1Password's system authentication and `pkexec` fail instead of prompting.
      services.polkit.agent.enable = true;

      home-manager.users.${user} = {
        imports = [
          # niri-flake's nixos module injects this into home-manager; without that module,
          # nothing does
          inputs.niri-flake.homeModules.niri

          # The stylix target, also from that injection. Named here only: stylix's nixos module
          # declares it too, so naming it in the shared home module breaks nixos hosts.
          inputs.niri-flake.homeModules.stylix

          inputs.self.modules.homeManager.niri
        ];

        # the package the home module validates the generated KDL with: the niri that runs
        programs.niri.package = niri;
      };
    };
}
