let
  keys = [
    ../../secrets/yubikey/yubikey_sshkey_usbc.pub
    ../../secrets/yubikey/yubikey_sshkey_usba.pub
  ];

  # Identity shared by both module sets. Only `wheel` here: other groups are granted by the
  # modules that create them.
  account = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
  };

  hashedPassword = "$y$j9T$3SYXqLHQFhpwfTY8BHXmw.$cQGsYVD7CIWC22AJu1sX8qg4Po8Cyd00KzL9mAXa5F7";
in
{
  flake.modules.nixos.user =
    {
      config,
      pkgs,
      ...
    }:
    let
      user = config.constants.username;
    in
    {
      services.userborn.enable = true;

      security.pam.services.sudo.startSession = true;

      users = {
        mutableUsers = false;
        users = {
          ${user} = account // {
            openssh.authorizedKeys.keyFiles = keys;
            inherit hashedPassword;
            uid = config.constants.uid;
            shell = pkgs.nushell;
          };
        };
      };
    };

  flake.modules.harmonix.user =
    {
      config,
      pkgs,
      ...
    }:
    let
      user = config.constants.username;
    in
    {
      users.users.${user} = account // {
        # harmonix's name for `hashedPassword`
        password = hashedPassword;
        uid = config.constants.uid;
        shell = pkgs.nushell;
      };

      # harmonix has no `openssh.authorizedKeys`, so the key file is written directly. A 0444 copy,
      # not a store symlink: sshd's StrictModes ignores keys reached through the
      # group-writable store.
      environment.etc."ssh/authorized_keys.d/${user}" = {
        source = pkgs.concatText "authorized_keys" keys;
        mode = "0444";
      };

      # Not set on harmonix: `users.mutableUsers` and `services.userborn.enable` (userborn always
      # manages users), and `sudo.startSession` (harmonix's pam has no per-service switch).
    };
}
