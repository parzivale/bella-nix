{ inputs, ... }:
{
  # The baseline for every host, per class: an account, nix and name resolution, plus a scheduler
  # on finix. Not in `base`, which both classes import.
  flake.modules.nixos.system = {
    imports = with inputs.self.modules.nixos; [
      user
      nix
      systemd-resolved
    ];
  };

  flake.modules.finix.system =
    {
      config,
      lib,
      pkgs,
      modules,
      ...
    }:
    {
      imports =
        with inputs.self.modules.finix;
        [
          user
          nix
        ]
        ++ [
          modules.fcron
          modules.getty
          modules.sudo
        ];

      # A privileges backend; with none, nothing can escalate, including `deploy-user`'s rule.
      programs.sudo.enable = true;

      # polkit, so programs can ask for privileges (1Password, udisks). The agent is a session
      # service; see niri.
      services.polkit.enable = true;

      # elogind: libseat uses it to give the compositor the display and input devices, and greetd's
      # PAM stack uses it to create /run/user/<uid>.
      services.elogind.enable = true;

      # A text login, for when the graphical session fails. A default, so a host with a greeter
      # can turn it off (see niri).
      services.getty.enable = lib.mkDefault true;

      # Each unit's output to its own rotated log, /var/log/<unit>/current, with ISO 8601 times.
      # s6-log does not create /var/log, which early units can start before.
      providers.services.log.command = [
        "${pkgs.writeShellScript "s6-log-unit" ''
          ${pkgs.coreutils}/bin/mkdir -p /var/log
          exec ${pkgs.s6}/bin/s6-log T /var/log/"$1"
        ''}"
        "%n"
      ];

      # The syslog daemon. s6-socklog prints what programs send to /dev/log, so it lands in
      # /var/log/syslogd through the logger above.
      providers.services.units.syslogd = {
        description = "system logging daemon";
        type.service = {
          command = "${pkgs.s6}/bin/s6-socklog";
          readiness.waitFor.path.path = "/dev/log";
        };
        log = true;
      };

      # Errors and worse on the console. Unlike sysklogd, s6-socklog does not turn kernel
      # console logging off, so every message would draw over the greeter.
      boot.kernelParams = [ "loglevel=3" ];

      # No resolver module: `network` sets up resolution through resolvconf.

      # A backend for `providers.scheduler`, which has none by default, so scheduled tasks such as
      # nix's weekly garbage collection run. fcron is the only finix backend that runs user tasks
      # (modprobed-db). Its named intervals count uptime, not wall-clock time, so `weekly` runs less
      # often on a machine that sleeps.
      services.fcron.enable = true;

      # Raise the hard file descriptor limit, as systemd does on nixos (524288). Proton needs it to
      # lift its soft limit past 4096. Hard only, so programs using select() keep the default.
      environment.etc."security/limits.conf".text = ''
        ${config.constants.username}   hard   nofile   524288
      '';
    };
}
