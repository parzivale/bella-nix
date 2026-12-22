# Apple Silicon support for harmonix hosts: the asahi module tree and its packages. Hardware settings
# stay with the host. harmonix only: nixos imports nixos-apple-silicon directly.
{ inputs, ... }:
{
  flake.modules.harmonix.apple-silicon = {
    imports = [
      # The asahi module tree (unclassed, so harmonix can import it) and the compatibility layer that
      # maps its options. The layer turns asahi's speakersafetyd unit into
      # `services.speakersafetyd.enable` and asserts it, since speaker protection is required.
      inputs.nixos-apple-silicon.nixosModules.default
      inputs.community-modules.nixosModules.apple-silicon
    ];

    nixpkgs.overlays = [ inputs.nixos-apple-silicon.overlays.default ];
  };
}
