{ inputs, ... }:
let
  # One body for both classes; nixcord's module is in this user's imports on both.
  nixcord =
    homeManager:
    { config, ... }:
    let
      user = config.constants.username;
    in
    {
      imports = [ homeManager ];

      home-manager.users.${user}.imports = [
        inputs.nixcord.homeModules.nixcord
        inputs.self.modules.homeManager.nixcord
      ];

      state.preserve.users.${user} = {
        directories = [ { directory = ".local/share/discord-phoenix"; } ];
      };
    };
in
{
  # Discord Phoenix, the native client. Canary on x86_64; Linux ARM64 only has Development.
  flake.modules.homeManager.nixcord =
    { pkgs, ... }:
    {
      programs.nixcord = {
        enable = true;
        discord.phoenix = {
          enable = true;

          # Discord's Linux ARM64 build is too old to start, so it is patched past the expiry
          # check (DiscordPhoenixPatcher). x86_64 stays on the unpatched current build.
          patch.enable = pkgs.stdenv.hostPlatform.isAarch64;
        };
      };
    };

  flake.modules.nixos.nixcord = nixcord inputs.self.modules.nixos.home-manager;
  flake.modules.finix.nixcord = nixcord inputs.self.modules.finix.home-manager;
}
