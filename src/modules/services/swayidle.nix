{ inputs, ... }:
{
  flake.modules.homeManager.swayidle =
    { pkgs, ... }:
    let
      lock_service = "${pkgs.systemd}/bin/systemctl --user start swaylock.service";
      after_resume = pkgs.writeShellScript "swayidle-after-resume" ''
        ${pkgs.niri}/bin/niri msg action power-on-monitors
        while ! ${pkgs.niri}/bin/niri msg --json outputs | ${pkgs.gnugrep}/bin/grep -q '"logical":{'; do
          sleep 0.1
        done
        ${pkgs.systemd}/bin/systemctl --user restart awww.service awww-overview.service
      '';
    in
    {
      services.swayidle = {
        enable = true;
        timeouts = [
          {
            timeout = 180;
            command = lock_service;
          }
          {
            timeout = 300;
            command = "${pkgs.niri}/bin/niri msg action power-off-monitors";
            resumeCommand = "${pkgs.niri}/bin/niri msg action power-on-monitors";
          }
        ];
        events = {
          before-sleep = lock_service;
          after-resume = "${after_resume}";
          lock = lock_service;
        };
      };

      programs.swaylock = {
        enable = true;
        package = pkgs.swaylock-effects;
        settings = {
          show-failed-attempts = true;
          indicator-idle-visible = true;
        };
      };
    };

  flake.modules.nixos.swayidle =
    { config, pkgs, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [
        inputs.self.modules.nixos.home-manager
        # `pkgs.niri` below is nixpkgs', the same package niri.nix runs.
        inputs.self.modules.nixos.niri
      ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.swayidle ];

      systemd.user.services.swaylock = {
        description = "Screen locker";
        after = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        wantedBy = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.swaylock-effects}/bin/swaylock --clock --fade-in 1";
          Restart = "no";
        };
      };
    };

  # The lock and the wallpaper restart are scripts here, not `systemctl --user` services:
  #
  #   the lock script does nothing if swaylock is already up, so a timeout and before-sleep
  #   do not start two
  #   after-resume kills the wallpaper daemons and the supervisor restarts them, since the
  #   contract has no restart (see `niri/wallpaper.nix`)
  #
  # Settings still come from home-manager's `swaylock.enable`.
  flake.modules.harmonix.swayidle =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      user = config.constants.username;
      userCfg = config.users.users.${user};

      # The running niri, not nixpkgs': `niri msg`'s IPC changes between builds. The nixos half
      # uses `pkgs.niri` and has the same mismatch.
      niri = lib.getExe config.programs.niri.package;

      # `-f` so swayidle is not blocked waiting for the screen to unlock, and the
      # guard so a second trigger does not stack a second locker on the first.
      lock = pkgs.writeShellScript "lock" ''
        set -eu

        if ${pkgs.procps}/bin/pgrep -x swaylock > /dev/null; then
          exit 0
        fi

        exec ${pkgs.swaylock-effects}/bin/swaylock --clock --fade-in 1 -f
      '';

      after_resume = pkgs.writeShellScript "swayidle-after-resume" ''
        set -eu

        ${niri} msg action power-on-monitors

        while ! ${niri} msg --json outputs | ${pkgs.gnugrep}/bin/grep -q '"logical":{'; do
          ${pkgs.coreutils}/bin/sleep 0.1
        done

        # killed, not restarted: the supervisor starts it again, and each awww unit sets its
        # image on start
        ${pkgs.procps}/bin/pkill -x awww-daemon || true
      '';
    in
    {
      imports = [
        inputs.self.modules.harmonix.user-services
        inputs.self.modules.harmonix.home-manager
        inputs.self.modules.harmonix.niri
      ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.swayidle ];

      # Lock before suspending, from the suspend side. swayidle's `before-sleep` waits for
      # login1's PrepareForSleep, which elogind sends and sessiond (and its login1 proxy) do not.
      # The hook runs as root, so the lock script runs as the user in their Wayland session,
      # through setpriv: runuser goes through pam, and there is no `runuser` pam service, so
      # `other` refuses it. setpriv keeps root's environment, hence HOME, for swaylock's config;
      # swaylock -f returns once the screen is locked, so suspend waits for it, up to 5s. On
      # elogind both fire, and the script's guard keeps one locker.
      providers.resumeAndSuspend.hooks.lock = {
        event = "suspend";
        action = ''
          uid=$(${pkgs.coreutils}/bin/id -u ${user})
          for socket in /run/user/"$uid"/wayland-[0-9]; do
            [ -S "$socket" ] || continue
            ${pkgs.util-linux}/bin/setpriv --reuid=${user} --regid=${userCfg.group} --init-groups -- \
              ${pkgs.coreutils}/bin/env HOME=${userCfg.home} \
              XDG_RUNTIME_DIR=/run/user/"$uid" WAYLAND_DISPLAY="''${socket##*/}" \
              ${pkgs.coreutils}/bin/timeout 5 ${lock} || true
          done
        '';
      };

      # A pam service for swaylock. Without one pam falls back to `other`, which denies every
      # password. The stack is `login`'s, as in harmonix's hyprlock module.
      security.pam.services.swaylock = {
        text = config.security.pam.services.login.text;
      };

      providers.services.users.${config.constants.username}.units.swayidle = {
        description = "idle manager";

        # A script, so the unit's command is one word: implementations split `command`
        # differently, and some arguments here are commands with spaces. `exec` keeps swayidle
        # the supervised process.
        type.service.command = toString (
          pkgs.writeShellScript "swayidle-session" ''
            exec ${
              lib.escapeShellArgs [
                "${pkgs.swayidle}/bin/swayidle"
                "-w"
                "timeout"
                "180"
                "${lock}"
                "timeout"
                "300"
                "${niri} msg action power-off-monitors"
                "resume"
                "${niri} msg action power-on-monitors"
                "before-sleep"
                "${lock}"
                "lock"
                "${lock}"
                "after-resume"
                "${after_resume}"
              ]
            }
          ''
        );
      };
    };
}
