{ inputs, ... }:
let
  # The keyring itself is per-user state, and both classes implement
  # `state.preserve`, so that part is the same either way.
  keyrings =
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      state.preserve.users.${user} = {
        directories = [
          {
            directory = ".local/share/keyrings";
            mode = "0700";
          }
        ];
      };
    };
in
{
  flake.modules.nixos.keyring = {
    imports = [ keyrings ];

    services.gnome.gnome-keyring.enable = true;

    security.pam.services = {
      login.enableGnomeKeyring = true;
      greetd.enableGnomeKeyring = true;
    };
  };

  flake.modules.harmonix.keyring =
    { modules, ... }:
    {
      imports = [
        keyrings
        modules.gnome-keyring
      ];

      # `programs` rather than `services.gnome`, and the module does rather
      # more: the daemon needs `cap_ipc_lock` to keep secrets out of swap, so
      # it sets up a wrapper, registers the dbus services and the portal.
      programs.gnome-keyring.enable = true;

      # No `enableGnomeKeyring` for pam: harmonix's pam module has no such switch, so the keyring
      # is unlocked by hand.
    };
}
