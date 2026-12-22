let
  # shared by both classes; only the option paths differ
  substituters = [
    "https://cache.nixos.org"
    "https://nix-community.cachix.org"
    "https://nixos-apple-silicon.cachix.org"
  ];

  trusted-public-keys = [
    "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
    "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    "nixos-apple-silicon.cachix.org-1:8psDu5SA5dAD7qA0zMy5UT292TxeEPzIz8VVEr2Js20="
    (builtins.readFile ../../secrets/master/nix-deploy/deploy-key.pub)
  ];

  settings = {
    download-buffer-size = 268435456;
    # a list: nixpkgs requires one, and harmonix renders it the same
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    use-xdg-base-directories = true;
    inherit substituters trusted-public-keys;
  };
in
{
  flake.modules.nixos.nix =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # A mergeable front for `nixpkgs.config.permittedInsecurePackages`, which replaces rather
      # than merges between modules. Takes package names, not packages: it is read while pkgs is
      # being built.
      options.permittedInsecurePackages = lib.mkOption {
        type = with lib.types; listOf str;
        default = [ ];
        example = [ "olm-3.2.16" ];
        description = ''
          Package names, with versions, to forward to
          {option}`nixpkgs.config.permittedInsecurePackages`. Unlike that option
          this one merges, so any number of modules may contribute.
        '';
      };

      config = {
        nixpkgs.config = {
          allowUnfree = true;
          inherit (config) permittedInsecurePackages;
        };

        nix = {
          package = pkgs.nixVersions.latest;
          inherit settings;

          optimise = {
            automatic = true;
            dates = "daily";
          };

          gc = {
            automatic = true;
            dates = "weekly";
            options = "--delete-older-than 30d";
          };
        };
      };
    };

  flake.modules.harmonix.nix =
    { pkgs, modules, ... }:
    {
      imports = [
        modules.nix-daemon
        modules.nix-collect-garbage
      ];

      nixpkgs.config.allowUnfree = true;

      services.nix-daemon = {
        enable = true;
        package = pkgs.nixVersions.latest;

        settings = settings // {
          # the daemon deduplicates as it writes, instead of nixos's `nix.optimise` timer
          auto-optimise-store = true;
        };
      };

      # weekly garbage collection, as `nix.gc` on nixos
      services.nix-collect-garbage = {
        enable = true;
        interval = "weekly";
        extraArgs = [
          "--delete-older-than"
          "30d"
        ];
      };
    };
}
