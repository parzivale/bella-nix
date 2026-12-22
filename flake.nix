{
  description = "Bella nix configs";

  # Inputs
  # https://nixos.org/manual/nix/unstable/command-ref/new-cli/nix3-flake.html#flake-inputs
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      # flake-parts only reads `.lib`, so use our nixpkgs
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # not following our nixpkgs: chaotic's binary cache is built against its own pin
    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable";

    agenix = {
      url = "github:yaxitech/ragenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # unused; re-enable together with the `package` override in programs/wezterm.nix
    # wezterm = {
    #   url = "github:parzivale/wezterm?dir=nix";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    agenix-rekey = {
      url = "github:parzivale/agenix-rekey";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # for its home-manager module only; niri itself comes from nixpkgs
    niri-flake = {
      url = "github:sodiboo/niri-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        # only niri-flake's own checks use this; avoids locking a third nixpkgs
        nixpkgs-stable.follows = "nixpkgs";
      };
    };

    nixcord = {
      url = "github:4evy/nixcord";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        nixpkgs-packages.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager = {
          follows = "home-manager";
          inputs.nixpkgs.follows = "nixpkgs";
        };
      };
    };

    # unused: services/walker.nix is not imported. Uncomment both to bring walker back.
    # elephant = {
    #   url = "github:abenz1267/elephant";
    #   inputs = {
    #     nixpkgs.follows = "nixpkgs";
    #   };
    # };
    # walker = {
    #   url = "github:abenz1267/walker";
    #   inputs = {
    #     nixpkgs.follows = "nixpkgs";
    #     elephant = {
    #       follows = "elephant";
    #       inputs = {
    #         nixpkgs.follows = "nixpkgs";
    #       };
    #     };
    #   };
    # };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    gtnh-nix = {
      url = "github:parzivale/gtnh-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
      };
    };

    nixos-apple-silicon = {
      url = "github:nix-community/nixos-apple-silicon";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    preservation.url = "github:nix-community/preservation";

    nix-minecraft = {
      url = "github:Infinidoge/nix-minecraft";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    playit-nixos-module = {
      url = "github:pedorich-n/playit-nixos-module";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
      };
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak";

    # no inputs of its own to follow
    harmonix.url = "github:harmonix-community/harmonix";

    # Likewise.
    community-modules.url = "github:harmonix-community/community-modules";

    jev-bot = {
      url = "github:parzivale/jev-bot";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Not following our nixpkgs: it pins a tested one, which its binary cache is built from.
    autolith = {
      url = "github:lambda-symbolics/autolith";
      inputs.flake-parts.follows = "flake-parts";
    };

    xdg-desktop-portal-termfilepickers = {
      url = "github:Guekka/xdg-desktop-portal-termfilepickers";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
        treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";
      };
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      inherit (import ./lib.nix { inherit inputs systems; })
        modules
        hostModules
        flakeModulesOption
        hostOutputs
        ;
    in
    flake-parts.lib.mkFlake
      {
        inherit inputs;
      }
      {
        imports = [
          inputs.agenix-rekey.flakeModule
          flakeModulesOption
        ]
        ++ modules
        ++ hostModules;

        inherit systems;

        flake = hostOutputs;

        perSystem =
          {
            config,
            pkgs,
            system,
            lib,
            ...
          }:
          {
            # only nodes with the agenix module: agenix-rekey refuses to run otherwise
            agenix-rekey.nixosConfigurations = lib.filterAttrs (
              _: node: node.config ? age
            ) inputs.self.nixosConfigurations;
            formatter = pkgs.nixfmt-tree;

            devShells = {
              default = pkgs.mkShell {
                nativeBuildInputs = [
                  config.agenix-rekey.package
                ];

                packages = with pkgs; [
                  nushell
                  age
                  openssl
                  coreutils
                  avahi
                  age-plugin-fido2-hmac
                  nixos-anywhere
                  deploy-rs
                  statix
                  deadnix
                  nixfmt-tree
                  xray
                  (pkgs.runCommand "bnix" { nativeBuildInputs = [ pkgs.nushell ]; } ''
                    cp -r ${inputs.self} $out
                    chmod -R u+w $out
                    mv $out/scripts $out/bin
                    mv $out/bin/mod.nu $out/bin/bnix
                    chmod +x $out/bin/bnix
                    patchShebangs $out/bin/bnix
                  '')
                ];
              };
            };
          };
      };
}
