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

        # scroll steps per touchpad travel or wheel click (default 3). helix moves one line per
        # step: see editor.scroll-lines
        settings.scrollback.multiplier = 20.0;
      };
    };

  flake.modules.nixos.foot = foot inputs.self.modules.nixos.home-manager;
  flake.modules.harmonix.foot = foot inputs.self.modules.harmonix.home-manager;
}
