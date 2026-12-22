{ inputs, ... }:
let
  # The user's home-manager config: `programs.*`, `home.*` and `xdg.*`, the same on both classes.
  home =
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      home-manager.users.${user} = {
        programs.home-manager.enable = true;

        # use-xdg-base-directories is set (nix.nix), but home-manager detects it from
        # `nix.settings`, which harmonix lacks, so it would use ~/.nix-profile. A no-op on nixos, where
        # the profile is /etc/profiles/per-user/<name>.
        nix.assumeXdg = true;

        xdg.userDirs =
          let
            dump = "${config.home-manager.users.${user}.home.homeDirectory}/dmp";
          in
          {
            setSessionVariables = false;
            enable = true;
            createDirectories = true;
            desktop = dump;
            documents = dump;
            download = dump;
            music = dump;
            pictures = dump;
            templates = dump;
            videos = dump;
            publicShare = dump;
            projects = dump;
          };
      };
    };
in
{
  flake.modules.nixos.home-manager = {
    imports = [
      home
      inputs.home-manager.nixosModules.default
    ];

    home-manager = {
      backupFileExtension = "bak";

      useGlobalPkgs = true;
      useUserPackages = true;
    };
  };

  flake.modules.harmonix.home-manager = {
    imports = [
      home
      inputs.community-modules.nixosModules.home-manager
    ];

    # Our home-manager input as the source community-modules imports from, so harmonix matches the
    # nixos hosts and the import is not IFD.
    nixpkgs.overlays = [
      (final: prev: {
        home-manager = prev.home-manager.overrideAttrs { src = inputs.home-manager; };
      })
    ];

    # No `useGlobalPkgs`, `useUserPackages` or `backupFileExtension`: the harmonix module already uses
    # the system's pkgs and `users.users.<name>.packages`, and makes no backups.
    #
    # There is no systemd user session, so `systemd.user.services` does nothing. User services go
    # through `user-services`.
  };
}
