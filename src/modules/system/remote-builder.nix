{ inputs, ... }:
let
  # The account remote builds log in as.
  account = {
    isSystemUser = true;
    group = "nix-build";
  };

  keys = [ ../../secrets/master/nix-builder/nix-builder-key.pub ];
in
{
  flake.modules.nixos.remote-builder =
    { pkgs, ... }:
    {
      # Builders sign what they build, since other machines use it.
      imports = [
        inputs.self.modules.nixos.signed-nix
        inputs.self.modules.nixos.openssh
      ];

      users.groups.nix-build = { };
      users.users.nix-builder = account // {
        shell = pkgs.bash;
        openssh.authorizedKeys.keyFiles = keys;
      };

      nix.settings.trusted-users = [ "nix-builder" ];
      services.openssh.settings.AllowUsers = [ "nix-builder" ];
    };

  flake.modules.harmonix.remote-builder =
    { pkgs, ... }:
    {
      imports = [
        inputs.self.modules.harmonix.signed-nix
        inputs.self.modules.harmonix.openssh
      ];

      users.groups.nix-build = { };
      users.users.nix-builder = account // {
        shell = pkgs.bash;
      };

      # harmonix configures the daemon directly, not through `nix.settings`.
      services.nix-daemon.settings.trusted-users = [ "nix-builder" ];
      services.openssh.settings.AllowUsers = [ "nix-builder" ];

      # As in `user`: the key file is written directly, as a 0444 copy.
      environment.etc."ssh/authorized_keys.d/nix-builder" = {
        source = pkgs.concatText "authorized_keys" keys;
        mode = "0444";
      };
    };
}
