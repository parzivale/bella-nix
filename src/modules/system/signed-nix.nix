{ inputs, ... }:
let
  # The key the deployer signs closures with, so a target will accept them.
  key = ../../secrets/master/nix-deploy/deploy-key.age;
in
{
  flake.modules.nixos.signed-nix =
    { config, ... }:
    {
      imports = [ inputs.self.modules.nixos.secrets ];

      age.secrets.deploy-key.rekeyFile = key;

      nix.settings.secret-key-files = [ config.age.secrets.deploy-key.path ];
    };

  flake.modules.harmonix.signed-nix =
    {
      config,
      modules,
      lib,
      ...
    }:
    {
      imports = [
        inputs.self.modules.harmonix.secrets
        modules.nix-daemon
      ];

      age.secrets.deploy-key.rekeyFile = key;

      # the daemon's settings; `nix.settings` on nixos
      services.nix-daemon.settings.secret-key-files = [ config.age.secrets.deploy-key.path ];

      # No key in a VM (see `secrets`), and the daemon fails every build without one.
      virtualisation.vmVariant.services.nix-daemon.settings.secret-key-files = lib.mkForce [ ];
    };
}
