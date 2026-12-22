{
  moduleWithSystem,
  inputs,
  ...
}:
let
  # foot runs in the foreground until the picker exits, as the portal needs
  terminal = pkgs: [ "${pkgs.foot}/bin/foot" ];
in
{
  flake.modules.nixos.xdg-desktop-portal-termfilepickers = moduleWithSystem (
    { inputs', ... }:
    { pkgs, ... }:
    {
      imports = [
        inputs.xdg-desktop-portal-termfilepickers.nixosModules.default
      ];

      services.xdg-desktop-portal-termfilepickers = {
        enable = true;
        package = inputs'.xdg-desktop-portal-termfilepickers.packages.default;
        config.terminal_command = terminal pkgs;
      };

      xdg.portal = {
        enable = true;
        config.common.default = [ "gtk" ];
      };
    }
  );

  # The upstream module is not imported: it is a systemd user unit, which does not carry over.
  # The package ships a `.portal` file but no D-Bus service file, so it is started as a unit.
  flake.modules.harmonix.xdg-desktop-portal-termfilepickers = moduleWithSystem (
    { inputs', ... }:
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      package = inputs'.xdg-desktop-portal-termfilepickers.packages.default;

      settings = (pkgs.formats.toml { }).generate "termfilepickers.toml" {
        terminal_command = terminal pkgs;

        # defaults from the upstream nixos module; without them the portal fails to start with a
        # misleading "missing field" TOML error
        open_file_script_path = "${package}/share/wrappers/yazi-open-file.nu";
        save_file_script_path = "${package}/share/wrappers/yazi-save-file.nu";
        save_files_script_path = "${package}/share/wrappers/yazi-save-file.nu";
      };
    in
    {
      imports = [ inputs.self.modules.harmonix.user-services ];

      xdg.portal = {
        enable = true;
        portals = [ package ];
        config.common = {
          default = [ "gtk" ];
          "org.freedesktop.impl.portal.FileChooser" = [ "termfilepickers" ];
        };
      };

      providers.services.users.${config.constants.username}.units.xdg-desktop-portal-termfilepickers = {
        description = "terminal file chooser portal";

        # `--config-path`, as the upstream unit passes
        type.service.command = lib.escapeShellArgs [
          "${package}/bin/xdg-desktop-portal-termfilepickers"
          "--config-path"
          "${settings}"
        ];
      };
    }
  );
}
