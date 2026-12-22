{ inputs, ... }:
let
  # The theme, shared by the nixos and harmonix modules. On nixos the nixos module passes it to
  # home-manager; on harmonix it is set on the home directly.
  theme = pkgs: image: {
    enable = true;
    inherit image;
    base16Scheme = ./themes/catppuccin-macchiato.yaml;

    # set explicitly: targets treat the default, "either", as light
    polarity = "dark";

    icons = {
      package = pkgs.papirus-icon-theme;
      dark = "Papirus-Dark";

      # unused while polarity is dark; a real theme in case that changes
      light = "Papirus-Light";

      enable = true;
    };

    cursor = {
      package = pkgs.nordzy-cursor-theme;
      name = "Nordzy-cursors";
      size = 32;
    };
    fonts = {
      sansSerif = {
        package = pkgs.atkinson-hyperlegible-next;
        name = "Atkinson Hyperlegible Next";
      };
      serif = {
        package = pkgs.atkinson-hyperlegible-next;
        name = "Atkinson Hyperlegible Next";
      };
      monospace = {
        package = pkgs.maple-mono.NF-CN;
        name = "Maple Mono NF CN";
      };
      emoji = {
        package = pkgs.noto-fonts-color-emoji;
        name = "Noto Color Emoji";
      };
      sizes.popups = 14;
    };
  };
in
{
  flake.modules.homeManager.stylix =
    { osConfig, ... }:
    let
      user = osConfig.constants.username;
    in
    {
      stylix.targets.zen-browser.profileNames = [ user ];
      xdg.desktopEntries = {
        qt5ct = {
          name = "Qt5 Settings";
          noDisplay = true;
        };
        qt6ct = {
          name = "Qt6 Settings";
          noDisplay = true;
        };
        kvantummanager = {
          name = "Kvantum Manager";
          noDisplay = true;
        };
      };
    };

  flake.modules.nixos.stylix =
    {
      pkgs,
      config,
      ...
    }:
    let
      user = config.constants.username;
    in
    {
      imports = [
        inputs.stylix.nixosModules.default
        inputs.self.modules.nixos.home-manager
      ];
      programs.dconf.enable = true;

      home-manager.users.${user}.imports = [ inputs.self.modules.homeManager.stylix ];

      stylix = theme pkgs config.constants.bg_img;
    };

  # stylix's nixos module cannot be imported into harmonix (`_class = "nixos"`), so harmonix uses its
  # home-manager module, which covers the same options and most targets. Of the nixos-only
  # targets, only `console` applies here; it is set below.
  flake.modules.harmonix.stylix =
    { config, pkgs, ... }:
    let
      user = config.constants.username;
      colors = config.home-manager.users.${user}.lib.stylix.colors;
    in
    {
      imports = [
        inputs.self.modules.harmonix.home-manager
        inputs.self.modules.harmonix.user
      ];

      # Link /share/icons into profiles, so icon themes are found. Off by default on harmonix.
      xdg.icons.enable = true;

      # dconf on the session bus, which home-manager needs to load stylix's settings; fontconfig
      # for fc-list and fc-match.
      environment.systemPackages = [
        pkgs.dconf
        pkgs.fontconfig
      ];

      # The fallback font families, on by default on the nixos hosts (niri-flake), for glyphs
      # the theme fonts lack.
      fonts.enableDefaultPackages = true;

      # fontconfig, off by default on harmonix. Without /etc/fonts, no font is found.
      fonts.fontconfig.enable = true;

      # The theme's fonts, system-wide. stylix installs them only in the user's profile, so
      # root has none, and tiny-dfr (the Touch Bar, as root) cannot start.
      fonts.packages =
        let
          fonts = config.home-manager.users.${user}.stylix.fonts;
        in
        map (k: fonts.${k}.package) [
          "serif"
          "sansSerif"
          "monospace"
          "emoji"
        ];

      # prefer the theme's fonts system-wide
      fonts.fontconfig.defaultFonts =
        let
          fonts = config.home-manager.users.${user}.stylix.fonts;
        in
        {
          serif = [ fonts.serif.name ];
          sansSerif = [ fonts.sansSerif.name ];
          monospace = [ fonts.monospace.name ];
          emoji = [ fonts.emoji.name ];
        };

      home-manager.users.${user} =
        {
          pkgs,
          osConfig,
          ...
        }:
        {
          imports = [
            # the nixos module imports this itself; here it is named
            inputs.stylix.homeModules.stylix
            inputs.self.modules.homeManager.stylix
          ];

          # Both settings below default to on only inside a nixos system (`nixosConfig`), which
          # the harmonix home-manager port does not provide.
          stylix = theme pkgs osConfig.constants.bg_img // {
            # on by default only inside a nixos system; generates the Kvantum and qt5ct/qt6ct config
            targets.qt.enable = true;
          };

          # on by default only inside a nixos system; without it the theme fonts are not used
          fonts.fontconfig.enable = true;
        };

      # stylix's console target, which needs the nixos module: the palette in console order,
      # eight normal then eight bright.
      hardware.console.colors = with colors; [
        base00-hex
        red
        green
        yellow
        blue
        magenta
        cyan
        base05-hex
        base03-hex
        red
        green
        yellow
        blue
        magenta
        cyan
        base07-hex
      ];
    };
}
