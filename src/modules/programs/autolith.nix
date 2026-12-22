{ inputs, ... }:
let
  # Autolith's own cache. Its flake pins a tested nixpkgs, so it is not made to follow ours: with
  # ours, nothing would come from this cache. Its second, CI cache is left out on purpose.
  cache = {
    substituters = [ "https://symbolics.cachix.org" ];
    trusted-public-keys = [ "symbolics.cachix.org-1:Wdgpxequ4fzP4FAckIf4MqMG9OpNxWz6CttNwiGf4AI=" ];
  };

  # The same module for nixos and harmonix; `class` only picks which home-manager it imports.
  module =
    class:
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ inputs.self.modules.${class}.home-manager ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.autolith ];

      # Sign-ins, memory and channels. The cache holds compiled Lisp: on the tmpfs root it would
      # sit in RAM and be rebuilt after every boot.
      state.preserve.users.${user}.directories = [
        ".config/autolith"
        ".local/share/autolith"
        ".local/state/autolith"
        ".cache/autolith"
      ];
    };
in
{
  flake.modules.homeManager.autolith =
    { pkgs, ... }:
    {
      # Updated with `nix flake update autolith`; `autolith update` cannot change the store.
      home.packages = [ inputs.autolith.packages.${pkgs.stdenv.hostPlatform.system}.default ];
    };

  flake.modules.nixos.autolith = {
    imports = [ (module "nixos") ];
    nix.settings = cache;
  };

  flake.modules.harmonix.autolith = {
    imports = [ (module "harmonix") ];
    services.nix-daemon.settings = cache;
  };
}
