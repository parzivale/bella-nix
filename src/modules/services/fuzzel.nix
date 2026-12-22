{ inputs, ... }:
let
  fuzzel =
    homeManager:
    { config, pkgs, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ homeManager ];

      state.keybinds."Mod+Space" = [ "${pkgs.fuzzel}/bin/fuzzel" ];

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.fuzzel ];
    };
in
{
  flake.modules.homeManager.fuzzel =
    { pkgs, ... }:
    {
      programs.fuzzel = {
        enable = true;
        settings.main.terminal = "${pkgs.foot}/bin/foot";
      };
    };

  flake.modules.nixos.fuzzel = fuzzel inputs.self.modules.nixos.home-manager;
  flake.modules.harmonix.fuzzel = fuzzel inputs.self.modules.harmonix.home-manager;
}
