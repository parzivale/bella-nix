{
  # Keybinds that launch a program, declared without naming a compositor. A module gives the chord
  # and the command; the configured compositor reads them. Spawn bindings only: others are
  # compositor-specific.
  flake.modules.generic.keybinds =
    { lib, ... }:
    {
      options.state.keybinds = lib.mkOption {
        type = with lib.types; attrsOf (listOf str);
        default = { };
        example = lib.literalExpression ''
          {
            "Mod+Return" = [ "wezterm" ];
            "XF86AudioRaiseVolume" = [ "wpctl" "set-volume" "@DEFAULT_SINK@" "5%+" ];
          }
        '';
        description = ''
          Chords to spawn, as the command and its arguments.

          The chord is spelled the way the compositor spells it — `Mod+Return`,
          `XF86MonBrightnessUp` — because niri, sway and hyprland already agree
          on that, and inventing a third spelling to translate from would buy
          nothing.
        '';
      };
    };
}
