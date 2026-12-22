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
    { pkgs, options, ... }:
    {
      programs.nixcord = {
        enable = true;
        discord.phoenix = {
          enable = true;

          # Phoenix draws its window through Wayland but still opens the X display on start, which
          # makes niri start xwayland-satellite for it. Without DISPLAY it stays Wayland-only;
          # what it used X for (global keybinds, most likely) is lost.
          package = options.programs.nixcord.discord.phoenix.package.default.overrideAttrs (old: {
            preFixup = ''
              gappsWrapperArgs+=(--unset DISPLAY)
            ''
            + old.preFixup;
          });

          # Discord's Linux ARM64 build is too old to start, so it is patched past the expiry
          # check (DiscordPhoenixPatcher). x86_64 stays on the unpatched current build.
          patch.enable = pkgs.stdenv.hostPlatform.isAarch64;
        };
      };
    };

  flake.modules.nixos.nixcord = nixcord inputs.self.modules.nixos.home-manager;
  flake.modules.harmonix.nixcord = nixcord inputs.self.modules.harmonix.home-manager;
}
