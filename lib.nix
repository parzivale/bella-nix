# Flake-level helpers: how modules and hosts are found on disk, how each host
# is evaluated, and the deploy-rs nodes and checks built from them.
#
# `systems` is the flake's own list, from flake.nix; it is only read here.
{ inputs, systems }:
let
  inherit (inputs) nixpkgs self;
  inherit (nixpkgs) lib;
in
rec {
  vars = import ./vars.nix;

  # Each module is wrapped with a `key` from its repo-relative path (e.g.
  # "modules/programs/git.nix"), which the module system uses to dedupe and in errors. It must
  # differ from the path itself, or it would shadow the import it wraps.
  #
  # `module` is the path, or for a host file the path applied to its arguments.
  wrapModule = src: module: path: {
    key = "${baseNameOf src}/${lib.removePrefix "${toString src}/" (toString path)}";
    imports = [ module ];
  };

  # Every `.nix` file under `src`, at any depth. Anything else (facter.json,
  # host keys, firmware blobs) is skipped.
  nixFiles = src: builtins.filter (lib.hasSuffix ".nix") (lib.filesystem.listFilesRecursive src);

  # the directories directly under `dir`
  subdirs = dir: lib.filterAttrs (_: type: type == "directory") (builtins.readDir dir);

  # Every module under `src` as a flat list of wrapped modules. These are
  # flake-parts modules, called with flake-parts' own arguments.
  loadModules = src: map (path: wrapModule src path path) (nixFiles src);

  # One entry per host directory under `src`, keyed by hostname. Host files are
  # `{ inputs }: <module>`, applied here.
  loadHosts =
    src:
    lib.mapAttrs (
      name: _:
      let
        dir = src + "/${name}";
      in
      map (path: wrapModule src (inputs.flake-parts.lib.importApply path { inherit inputs; }) path) (
        nixFiles dir
      )
    ) (subdirs src);

  # Each directory under `src/hosts` is a class, evaluated by its entry in `builders`: nixos
  # through nixpkgs' nixosSystem, harmonix through `harmonixSystem`. Both land in `nixosConfigurations`.
  hosts = lib.mapAttrs (class: _: loadHosts (./src/hosts + "/${class}")) (subdirs ./src/hosts);
  modules = loadModules ./src/modules;

  # Every host gets `base` plus what it imports. Everything else is imported by name, so harmonix
  # hosts get no nixpkgs-only modules.
  hostModules = lib.concatLists (
    lib.mapAttrsToList (
      class:
      lib.mapAttrsToList (
        name: files: {
          flake.modules.${class}.${name}.imports = [ self.modules.generic.base ] ++ files;
        }
      )
    ) hosts
  );

  # `flake.modules`, as in flake-parts but with a `key` on each module. Without one, a module
  # reached through two importers (lazygit, through `cli` and `desktop`) is evaluated twice and
  # its lists merged twice. Declared here because a second declaration cannot add to
  # flake-parts' `apply`.
  flakeModulesOption =
    { lib, moduleLocation, ... }:
    let
      addInfo =
        class: name:
        let
          ident = "${toString moduleLocation}#modules.${lib.strings.escapeNixIdentifier class}.${lib.strings.escapeNixIdentifier name}";
          # `generic` modules get no `_class`, so they stay usable from any class
          class' = lib.optionalAttrs (class != "generic") { _class = class; };
        in
        module:
        # a function, so it is taken as a full module even as submodule shorthand (flake-parts#326)
        { ... }:
        class'
        // {
          _file = ident;
          key = ident;
          imports = [ module ];
        };
    in
    {
      options.flake.modules = lib.mkOption {
        type = lib.types.lazyAttrsOf (lib.types.lazyAttrsOf lib.types.deferredModule);
        description = "Groups of modules published by the flake, keyed by class.";
        apply = lib.mapAttrs (class: lib.mapAttrs (addInfo class));
      };
    };

  # Like harmonix's own `harmonixSystem`, but evaluated with `class = "harmonix"`, so importing a
  # `modules.nixos` module into a harmonix host fails at the import. harmonix's modules declare no class.
  #
  # `args.modules` is the host's module list; the `modules` specialArg is harmonix's module set
  # (`modules.facter` and so on).
  harmonixSystem =
    args@{
      specialArgs ? { },
      modules,
    }:
    let
      eval = lib.evalModules {
        class = "harmonix";
        specialArgs = specialArgs // {
          modules = inputs.harmonix.nixosModules;
        };
        modules = [
          inputs.harmonix.nixosModules.default

          # the flake's nixpkgs; the host sets `nixpkgs.hostPlatform`
          { nixpkgs.source = inputs.nixpkgs; }
        ]
        ++ args.modules;
      };
    in
    eval
    // {
      inherit (eval._module.args) pkgs;
      inherit lib;
    };

  # one builder per host class (directory under `src/hosts`)
  builders = {
    nixos = lib.nixosSystem;
    harmonix = harmonixSystem;
  };

  mkHost =
    class: hostName:
    (builders.${class} or (throw "lib.nix: no builder for host class `${class}` (src/hosts/${class})"))
      {
        specialArgs = { inherit vars hostName; };
        modules = [ self.modules.${class}.${hostName} ];
      };

  hostSystem = hostName: self.nixosConfigurations.${hostName}.pkgs.stdenv.hostPlatform.system;

  # Both classes deploy through nixos' activation, which harmonix supports through its
  # nixos-compat module (`system.build.toplevel`, `boot.loader.systemd-boot.enable`).
  mkDeployForHost = hostName: {
    hostname = hostName + "." + vars.tailscale_dns;
    profiles.system.path =
      inputs.deploy-rs.lib.${hostSystem hostName}.activate.nixos
        self.nixosConfigurations.${hostName};
  };

  # `nixosConfigurations`, `deploy` and `checks` for every host under `src/hosts`
  hostOutputs = mkHosts (builtins.mapAttrs (_: builtins.attrNames) hosts);

  mkHosts = classes: {
    nixosConfigurations = lib.concatMapAttrs (class: names: lib.genAttrs names (mkHost class)) classes;

    deploy = {
      sshUser = vars.username;
      user = "root";
      interactiveSudo = false;

      # Prefixed to every privileged command, with `user` appended: `sudo <wrapper> root
      # <command>`. The wrapper gives sudoers a fixed path, and checks the closure's signature
      # before activation. See `deploy-user`.
      sudo = "sudo /run/current-system/sw/bin/deploy-activate";

      nodes = lib.genAttrs (lib.concatLists (lib.attrValues classes)) mkDeployForHost;
      confirmTimeout = 120;
      activationTimeout = 180;
    };

    # only the systems this flake builds for, not every system deploy-rs supports
    checks = lib.genAttrs systems (
      system:
      let
        deployLib = inputs.deploy-rs.lib.${system};

        # Both checks build the node's closure, so each system checks only its own hosts.
        nodesHere = lib.filterAttrs (hostName: _: hostSystem hostName == system) self.deploy.nodes;

        checksFor = nodes: deployLib.deployChecks (self.deploy // { inherit nodes; });
      in
      {
        inherit (checksFor nodesHere) deploy-schema;
      }
      # one activation check per host, so a failure names the host
      // lib.mapAttrs' (
        hostName: node:
        lib.nameValuePair "deploy-activate-${hostName}"
          (checksFor {
            ${hostName} = node;
          }).deploy-activate
      ) nodesHere
    );
  };
}
