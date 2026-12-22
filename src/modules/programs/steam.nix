{ inputs, ... }:
let
  # Steam app IDs that launch without gamescope, for games that will not run
  # under it. The ID is the number in the game's store URL.
  gamescopeOptOut = [ ];

  # Runs a command nested in gamescope at the size and refresh rate of the
  # output it starts on. Every game goes through it via
  # `gameWrappers` below; extra gamescope flags go before a `--`:
  #
  #   gamescope-run -F fsr -w 1920 -h 1080 -- <command>
  #
  # `gamescope` and `niri` come from PATH, which steam's sandbox inherits, so a setcap
  # gamescope in /run/wrappers wins. niri is optional.
  gamescope-run =
    pkgs:
    pkgs.writers.writeNuBin "gamescope-run" ''
      # niri knows which output has focus, so ask it when it is there.
      def niri-mode [] {
        let output = niri msg --json focused-output | from json
        let mode = $output.modes | get $output.current_mode
        { width: $mode.width, height: $mode.height, refresh: ($mode.refresh_rate / 1000) }
      }

      # Any compositor implements wl_output, but it has no notion of focus, so
      # the biggest output's current mode stands in for "the one I'm at".
      def wl-output-mode [] {
        ^${pkgs.wayland-utils}/bin/wayland-info --interface wl_output
        | lines
        | str trim
        | window 2
        | where {|pair| ($pair.1 | str starts-with 'flags:') and ($pair.1 | str contains 'current') }
        | each {|pair| $pair.0 | parse 'width: {width} px, height: {height} px, refresh: {refresh} Hz,' | first }
        | each {|mode| { width: ($mode.width | into int), height: ($mode.height | into int), refresh: ($mode.refresh | into float) } }
        | sort-by {|mode| $mode.width * $mode.height }
        | last
      }

      def --wrapped main [...rest] {
        let split = $rest | enumerate | where item == '--' | get index.0?
        let extra = if $split == null { [] } else { $rest | take $split }
        let game = if $split == null { $rest } else { $rest | skip ($split + 1) }

        # already inside gamescope: run the command as it is
        if ($env.GAMESCOPE_WAYLAND_DISPLAY? | is-not-empty) {
          exec ($game | first) ...($game | skip 1)
        }

        let mode = if ($env.NIRI_SOCKET? | is-not-empty) and (which niri | is-not-empty) {
          niri-mode
        } else {
          wl-output-mode
        }

        # No --expose-wayland: gamescope's Wayland server lacks protocols winewayland needs, so
        # games use X11 through its Xwayland.
        (^gamescope -f
          -W $mode.width -H $mode.height -r ($mode.refresh | math round)
          ...$extra
          -- ...$game)
      }
    '';

  # The wrappers every game runs through, outermost first. Each `exec`s the rest with the
  # game's command line, launch options included. On harmonix this is `programs.steam.gameWrappers`;
  # on nixos `launchShell` below runs it.
  #
  # gamemode registers the wrapper's own PID, not through gamemoderun's preload, which fails
  # inside Steam's runtime container. It comes before gamescope, which runs the game as a child.
  #
  # Opting out of gamescope is by app ID, since launch options are evaluated after this. Opted-out
  # games run on the desktop compositor and get Proton's Wayland driver.
  #
  # `gamescopeFlags` maps an app ID to extra gamescope flags: `apps.<name>.gamescope.flags` on
  # harmonix, empty on nixos.
  gameWrappers = pkgs: gamescopeFlags: [
    (pkgs.writeShellScript "steam-gamemode" ''
      ${pkgs.gamemode}/bin/gamemoded -r$$ >/dev/null 2>&1
      exec "$@"
    '')
    (pkgs.writeShellScript "steam-gamescope" ''
      ${pkgs.lib.optionalString (gamescopeOptOut != [ ]) ''
        case "''${SteamAppId:-''${SteamGameId:-}}" in
          ${pkgs.lib.concatMapStringsSep "|" toString gamescopeOptOut})
            export PROTON_ENABLE_WAYLAND=1
            exec "$@"
            ;;
        esac
      ''}
      ${pkgs.lib.optionalString (gamescopeFlags != { }) ''
        case "''${SteamAppId:-''${SteamGameId:-}}" in
          ${pkgs.lib.concatMapAttrsStringSep "\n  " (
            id: flags:
            ''${id}) exec ${gamescope-run pkgs}/bin/gamescope-run ${pkgs.lib.escapeShellArgs flags} -- "$@" ;;''
          ) gamescopeFlags}
        esac
      ''}
      exec ${gamescope-run pkgs}/bin/gamescope-run -- "$@"
    '')
  ];

  # nixpkgs' steam module has no `gameWrappers`, so on nixos the launch shell is written here.
  # Steam runs `$STEAM_GAME_LAUNCH_SHELL "<command line>"` without `-c`, so the command line
  # arrives as `$1`.
  launchShell =
    pkgs:
    pkgs.writeShellScript "steam-game-launch-shell" ''
      exec ${pkgs.lib.concatStringsSep " " (gameWrappers pkgs { })} /bin/sh -c "$1"
    '';

  # Library art for non-Steam games: grid 600x900, wide 920x430, hero 1920x620. The source
  # is scaled to cover and cropped from the middle, with `over` (e.g. a logo) on top. With no
  # size it is only converted to PNG.
  steamArt =
    pkgs:
    {
      name,
      src,
      size ? null,
      over ? null,
    }:
    pkgs.runCommand "${name}.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
      magick ${src} ${
        pkgs.lib.optionalString (size != null) "-resize ${size}^ -gravity center -extent ${size}"
      } ${
        pkgs.lib.optionalString (
          over != null
        ) ''\( ${over.src} -resize ${over.width}x \) -gravity ${over.gravity} -geometry +0+60 -composite''
      } $out
    '';
in
{
  flake.modules.nixos.steam =
    {
      config,
      pkgs,
      ...
    }:
    let
      user = config.constants.username;
    in
    {
      imports = [
        # proton-cachyos below comes from chaotic-nyx, not nixpkgs.
        inputs.self.modules.nixos.chaotic
        # `programs.gamemode` creates the gamemode group, so this is where
        # membership in it belongs.
        inputs.self.modules.nixos.user
      ];

      programs.steam = {
        enable = true;
        package = pkgs.steam.override {
          extraEnv = {
            STEAM_GAME_LAUNCH_SHELL = "${launchShell pkgs}";
          };
          extraPkgs = pkgs: [
            pkgs.gamemode
            pkgs.faudio
          ];
          extraLibraries = pkgs: [ pkgs.gamemode ];
        };
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        extraCompatPackages = [
          pkgs.proton-ge-bin
          pkgs.proton-cachyos_x86_64_v3
        ];
      };

      # Every game runs in gamescope through the launch shell above, at the size and refresh rate
      # found at launch. `gamescope-run` stays on PATH for opted-out games.
      programs.gamescope.enable = true;
      environment.systemPackages = [ (gamescope-run pkgs) ];

      programs.gamemode = {
        enable = true;
        settings = {
          general = {
            renice = 10;
            inhibit_screensaver = 1;
            desiredgov = "performance";
            igpu_desiredgov = "powersave";
            igpu_power_threshold = 0.3;
          };
          custom = {
            start = "${pkgs.libnotify}/bin/notify-send 'GameMode started'";
            end = "${pkgs.libnotify}/bin/notify-send 'GameMode ended'";
          };
        };
      };

      users.users.${user}.extraGroups = [ "gamemode" ];

      state.preserve.users.${user} = {
        directories = [
          {
            directory = ".steam";
            mode = "0755";
          }
          {
            directory = ".local/share/Steam";
            mode = "0755";
          }
        ];
      };
    };

  flake.modules.harmonix.steam =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      user = config.constants.username;
      art = steamArt pkgs;

      # Only games with a Steam app ID: a shortcut's ID is computed by
      # community-modules and not exposed, so there is nothing to match it by.
      gamescopeFlags = lib.mapAttrs' (_: app: lib.nameValuePair (toString app.appId) app.gamescope.flags) (
        lib.filterAttrs (
          _: app: app.appId != null && app.gamescope.flags != [ ]
        ) config.programs.steam.apps
      );

      # Star Stable's site: a 1920x1080 key art shot and the square brand mark.
      starstableKey = pkgs.fetchurl {
        url = "https://cms-proxy.starstable.com/65346/1788520888-iae_images_westphalian_1920x1080-1.jpg";
        hash = "sha256-AXsJVESi0BygouKUeqiE1IOFRvKUjXaW0PXg3pWbESQ=";
      };
      starstableMark = pkgs.fetchurl {
        url = "https://cms-proxy.starstable.com/65346/1648052887-ssom.webp";
        hash = "sha256-aK577WDj7dJSAP+6f8mmzdqowM4PCZpcw+xewjGzg9g=";
      };

      # What HoYoPlay itself shows for Genshin, from its launcher API
      # (hyp-connect getGames, hk4e_global): background, logo and icon.
      genshinBackground = pkgs.fetchurl {
        url = "https://fastcdn.hoyoverse.com/static-resource-v2/2026/09/12/544bf0d17e4570f886fd1b731a3274da_5003849349598617917.webp";
        hash = "sha256-91F1ckny2bxoOMTmOHjdexmmXcbb4e9VHFzajn17GQI=";
      };
      genshinLogo = pkgs.fetchurl {
        url = "https://fastcdn.hoyoverse.com/static-resource-v2/2026/03/30/ee8f064a6d814f521c401f9778ce0b2f_1125309761890426348.png";
        hash = "sha256-yZhNKv1uJf2USM+oGwwwbjSF42BRLksUaLDICPjpWO8=";
      };
      genshinIcon = pkgs.fetchurl {
        url = "https://fastcdn.hoyoverse.com/static-resource-v2/2026/09/14/d76a4a6df4220cde1f434ca696824ccb_2101223399950486130.png";
        hash = "sha256-KuBPQR+nUk1bMJLaoHxAMj8byq9CAtj0SRAPEYOGQOw=";
      };
    in
    {
      imports = [
        inputs.self.modules.harmonix.chaotic
        inputs.self.modules.harmonix.user
        inputs.community-modules.nixosModules.steam
        inputs.harmonix.nixosModules.gamemode

        # Added to community-modules' `apps` here rather than there, since gamescope-run
        # and the wrapper that reads this are this repo's.
        {
          options.programs.steam.apps = lib.mkOption {
            type = lib.types.attrsOf (
              lib.types.submodule {
                options.gamescope.flags = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                  example = [ "--force-grab-cursor" ];
                  description = ''
                    Extra gamescope flags for this game, passed to `gamescope-run`. Launch
                    options cannot carry these: by the time they are read the game is already
                    inside gamescope, and a nested `gamescope-run` runs the command as it is.
                    Needs `appId`.
                  '';
                };
              }
            );
          };
        }
      ];

      programs.steam = {
        enable = true;
        package = pkgs.steam.override {
          extraPkgs = pkgs: [
            pkgs.gamemode
            pkgs.faudio
          ];
          extraLibraries = pkgs: [ pkgs.gamemode ];
        };
        gameWrappers = gameWrappers pkgs gamescopeFlags;
        extraCompatPackages = [
          pkgs.proton-ge-bin
          pkgs.proton-cachyos_x86_64_v3
        ];

        # Merged into steam's own config when it starts. proton-ge-bin renames its tool
        # to plain "GE-Proton", so the name survives version bumps.
        apps = {
          # Both are mouse-look games whose camera spins or stops at the window edge in
          # gamescope unless the pointer is held in relative mode.
          deadlock = {
            appId = 1422450;
            gamescope.flags = [ "--force-grab-cursor" ];
          };
          infinity-nikki = {
            appId = 3164330;
            gamescope.flags = [ "--force-grab-cursor" ];
          };

          # The standalone launcher, not the Steam release. It is an electron-builder
          # installer, and under Proton it installs for all users, into Program Files -
          # not per-user, which is electron-builder's usual default.
          starstable = {
            shortcut.appName = "Star Stable Online";
            compatTool = "GE-Proton";
            installer = {
              url = "https://launcher-release-prod.starstable.com/latest/Star%20Stable%20Online%20Setup.exe";
              game = "drive_c/Program Files/Star Stable Online/Star Stable Online.exe";
            };
            # There is no logo with a transparent background, so no `logo`, and the
            # mark goes at the foot of the grid, where it covers leaves, not the horse.
            artwork = {
              grid = art {
                name = "starstable-grid";
                src = starstableKey;
                size = "600x900";
                over = {
                  src = starstableMark;
                  width = "220";
                  gravity = "south";
                };
              };
              wide = art {
                name = "starstable-wide";
                src = starstableKey;
                size = "920x430";
              };
              hero = art {
                name = "starstable-hero";
                src = starstableKey;
                size = "1920x620";
              };
              icon = art {
                name = "starstable-icon";
                src = starstableMark;
              };
            };
          };

          # HoYoPlay, installed from Genshin's installer. Games added in it share this prefix.
          # The path is the launcher stub, which stays put across updates. Renaming the attribute
          # orphans the install, since it names the prefix directory.
          hoyoplay = {
            shortcut.appName = "HoYoPlay";
            compatTool = "GE-Proton";
            # empty, not unset: an unset option keeps Steam's last value
            launchOptions = "";
            installer = {
              url = "https://download-porter.hoyoverse.com/download-porter/2026/10/13/GenshinImpact_install_20260924_hoyoverse.exe";
              game = "drive_c/Program Files/HoYoPlay/launcher.exe";
            };
            # Genshin's, since that is what it is here for.
            artwork = {
              grid = art {
                name = "genshin-grid";
                src = genshinBackground;
                size = "600x900";
                over = {
                  src = genshinLogo;
                  width = "480";
                  gravity = "south";
                };
              };
              wide = art {
                name = "genshin-wide";
                src = genshinBackground;
                size = "920x430";
              };
              hero = art {
                name = "genshin-hero";
                src = genshinBackground;
                size = "1920x620";
              };
              logo = genshinLogo;
              icon = genshinIcon;
            };
          };
        };
      };

      # No `remotePlay.openFirewall` or `dedicatedServer.openFirewall`: the community module has
      # neither, so a harmonix host wanting remote play opens steam's ports itself.

      # Every game in gamescope, as on NixOS. The option comes in with
      # community-modules' steam module, which imports its gamescope module.
      programs.gamescope.enable = true;
      environment.systemPackages = [ (gamescope-run pkgs) ];

      programs.gamemode = {
        enable = true;
        settings = {
          general = {
            renice = 10;
            inhibit_screensaver = 1;
            desiredgov = "performance";
            igpu_desiredgov = "powersave";
            igpu_power_threshold = 0.3;
          };
          custom = {
            start = "${pkgs.libnotify}/bin/notify-send 'GameMode started'";
            end = "${pkgs.libnotify}/bin/notify-send 'GameMode ended'";
          };
        };
      };

      users.users.${user}.extraGroups = [ "gamemode" ];

      state.preserve.users.${user} = {
        directories = [
          {
            directory = ".steam";
            mode = "0755";
          }
          {
            directory = ".local/share/Steam";
            mode = "0755";
          }
        ];
      };
    };
}
