{ inputs, ... }:
{
  # harmonix only: sessiond as the session manager. A host imports this or `elogind`.
  #
  # - sessiond tracks sessions: polkit (built with ConsoleKit support) asks it which session is
  #   active, and greetd's pam_sessiond creates /run/user/<uid>.
  # - seatd gives the compositor the display and input devices; sessiond has no seats.
  # - sessiond-uaccess grants the active session's user the devices tagged `uaccess` (sound, the
  #   yubikey's hidraw, cameras). gardendevd's own uaccess only works under (e)logind.
  #
  # Not sessiond-power: nothing here suspends or powers off as the user. A host handles its lid
  # itself (see the macbook's acpid handler).
  flake.modules.harmonix.sessiond =
    { config, ... }:
    {
      imports = with inputs.harmonix.nixosModules; [
        sessiond
        sessiond-uaccess
        seatd
      ];

      services.sessiond.enable = true;
      services.seatd.enable = true;
      services.sessiond-uaccess.enable = true;

      users.users.${config.constants.username}.extraGroups = [
        config.services.seatd.group

        # without (e)logind, NetworkManager's polkit rules want the group
        "networkmanager"
      ];
    };
}
