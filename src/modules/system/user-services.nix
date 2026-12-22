{ inputs, ... }:
{
  # A per-user service manager, like `systemd --user`: started by the user's session and stopped
  # with it, so its units inherit the session's environment. See `providers.services.users` in
  # harmonix. Imported by every module that runs a daemon in the session.
  flake.modules.harmonix.user-services =
    { config, ... }:
    let
      user = config.constants.username;
      hm = config.home-manager.users.${user};
    in
    {
      imports = [ inputs.harmonix.nixosModules.dinit ];

      # dinit supervises each user's tree; `dinit.enable` would make it PID 1 instead
      dinit.userSupervisor.enable = true;

      # home-manager's session variables, which nothing else applies here: profile.d is read only
      # by shells, and environment.d only by systemd's user manager. Both sources, since neither
      # covers the other (QT_QPA_PLATFORMTHEME needs QT_PLUGIN_PATH, from the systemd side).
      providers.services.users.${user}.sessionVariables =
        hm.home.sessionVariables // hm.systemd.user.sessionVariables;
    };
}
