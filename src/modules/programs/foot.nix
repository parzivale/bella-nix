{ inputs, ... }:
let
  # Identical either way: the bind goes through `state.keybinds`, and the
  # user's configuration is the same wherever it is evaluated.
  foot =
    homeManager:
    { config, pkgs, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ homeManager ];

      state.keybinds."Mod+Return" = [ "${pkgs.foot}/bin/foot" ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.foot ];
    };
in
{
  flake.modules.homeManager.foot =
    { pkgs, ... }:
    {
      # the clipboard for terminal programs, such as helix
      home.packages = [ pkgs.wl-clipboard ];

      # colours and font come from stylix
      programs.foot = {
        enable = true;

        # lines per scroll step, wheel and touchpad alike (default 3)
        settings.scrollback.multiplier = 5.0;
      };
    };

  flake.modules.nixos.foot = foot inputs.self.modules.nixos.home-manager;
  flake.modules.harmonix.foot = foot inputs.self.modules.harmonix.home-manager;
}
