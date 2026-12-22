{ inputs, ... }:
let
  # A machine deployments run from: it has the working copies.
  deployer =
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      state.preserve.users.${user} = {
        directories = [
          {
            directory = "develop";
            mode = "0755";
          }
        ];
      };
    };
in
{
  # `signed-nix` is here and on `remote-builder`, not on `deployable`: the key signs locally built
  # paths, so only machines that build for others hold it. Every machine trusts it (`nix`), which
  # is what `deploy-user` checks.
  flake.modules.nixos.deployer = {
    imports = [
      deployer
      inputs.self.modules.nixos.signed-nix
    ];
  };

  flake.modules.harmonix.deployer = {
    imports = [
      deployer
      inputs.self.modules.harmonix.signed-nix
    ];
  };
}
