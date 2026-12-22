{ inputs, ... }:
{
  # Imports chaotic-nyx's module once: importing an input's module from two places declares
  # its options twice, since it has no key to dedup on.
  flake.modules.nixos.chaotic = {
    imports = [ inputs.chaotic.nixosModules.default ];
  };

  # The overlay without the nixos module, which harmonix cannot use, plus its binary cache, read from
  # its flake so a rotated key follows the input.
  flake.modules.harmonix.chaotic = {
    nixpkgs.overlays = [ inputs.chaotic.overlays.default ];

    services.nix-daemon.settings = with inputs.chaotic.nixConfig; {
      substituters = extra-substituters;
      trusted-public-keys = extra-trusted-public-keys;
    };
  };
}
