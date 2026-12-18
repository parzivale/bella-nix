{ inputs, ... }:
{
  # A per-user service manager, like `systemd --user`: started by the user's session and stopped
  # with it, so its units inherit the session's environment. See `providers.services.users` in
  # finix. Imported by every module that runs a daemon in the session.
  #
  # dinit, the only backend that can supervise one user's tree; finit cannot run as a user.
  flake.modules.finix.user-services =
    { config, modules, ... }:
    let
      user = config.constants.username;
      hm = config.home-manager.users.${user};
    in
    {
      imports = [
        inputs.finix.nixosModules.dinit
        modules.s6-log
      ];

      # dinit supervises each user's tree; `dinit.enable` would make it PID 1 instead
      providers.services.user.backend = "dinit";

      # each of the user's units, and the session, to ~/.local/state/log/<name>, when s6-log is on
      services.s6-log.users = [ user ];

      # home-manager's session variables, which nothing else applies here: profile.d is read only
      # by shells, and environment.d only by systemd's user manager. Both sources, since neither
      # covers the other (QT_QPA_PLATFORMTHEME needs QT_PLUGIN_PATH, from the systemd side).
      providers.services.users.${user}.sessionVariables =
        hm.home.sessionVariables // hm.systemd.user.sessionVariables;
    };
}
