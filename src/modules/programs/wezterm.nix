{ inputs, ... }:
let
  # Identical either way: the bind goes through `state.keybinds`, and the
  # user's configuration is the same wherever it is evaluated.
  wezterm =
    homeManager:
    { config, pkgs, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ homeManager ];

      state.keybinds."Mod+Return" = [ "${pkgs.wezterm}/bin/wezterm" ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.wezterm ];
    };
in
{
  flake.modules.homeManager.wezterm =
    {
      pkgs,
      lib,
      osConfig,
      ...
    }:
    let
      user = osConfig.constants.username;
      currentHost = osConfig.networking.hostName;
      # Hosts are split by the module system that evaluates them, so the list
      # is the union of both trees rather than one directory.
      allHosts = builtins.attrNames (
        lib.filterAttrs (_: type: type == "directory") (
          builtins.readDir ../../hosts/nixos // builtins.readDir ../../hosts/harmonix
        )
      );
      remoteHosts = builtins.filter (name: name != currentHost && name != "bootstrap") allHosts;
    in
    {
      home.packages = [ pkgs.wl-clipboard ];
      programs = {
        wezterm = {
          enable = true;
          # package = inputs.wezterm.packages.${pkgs.stdenv.hostPlatform.system}.default;
          extraConfig =
            let
              sshDomains = lib.generators.toLua { } (
                map (host: {
                  name = host;
                  remote_address = host;
                  username = user;
                  multiplexing = "None";
                }) remoteHosts
              );
            in
            ''
              return {
                check_for_updates = false,
                front_end = "WebGpu",
                enable_tab_bar = false,
                enable_kitty_graphics = true,
                ssh_domains = ${sshDomains},
                keys = {
                  { key = "t", mods = "CTRL|SHIFT", action = wezterm.action.DisableDefaultAssignment },
                  { key = "t", mods = "SUPER", action = wezterm.action.DisableDefaultAssignment },
                  { key = "w", mods = "CTRL", action = wezterm.action.CloseCurrentTab { confirm = true } },
                  { key = "v", mods = "CTRL|SHIFT", action = wezterm.action.SplitHorizontal { domain = "CurrentPaneDomain" } },
                  { key = "h", mods = "CTRL|SHIFT", action = wezterm.action.SplitVertical { domain = "CurrentPaneDomain" } },
                  { key = "w", mods = "CTRL|SHIFT", action = wezterm.action.CloseCurrentPane { confirm = true } },
                },
              }
            '';
        };
      };

      xdg.desktopEntries = lib.listToAttrs (
        map (host: {
          name = "ssh-${host}";
          value = {
            name = "SSH: ${host}";
            exec = "wezterm connect ${host}";
            icon = "utilities-terminal";
            comment = "SSH into ${host} via WezTerm";
            categories = [
              "System"
              "TerminalEmulator"
            ];
          };
        }) remoteHosts
      );
    };

  flake.modules.nixos.wezterm = wezterm inputs.self.modules.nixos.home-manager;
  flake.modules.harmonix.wezterm = wezterm inputs.self.modules.harmonix.home-manager;
}
