{
  # State that should survive a wipe. Modules add to it; a host may implement it
  # (`services/preservation.nix` on nixos). Without an implementation it does nothing.
  flake.modules.generic.preserve =
    { lib, ... }:
    let
      # A path, or an attrset of per-entry settings that the implementation interprets.
      entries = lib.mkOption {
        type = with lib.types; listOf (either str attrs);
        default = [ ];
      };
    in
    {
      options.state.preserve = {
        directories = entries;
        files = entries;

        # Units that use the state above, declared with it. An implementation that sets up the state
        # while units run (finix without an initrd) orders them after it.
        units = lib.mkOption {
          type = with lib.types; listOf str;
          default = [ ];
        };

        users = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                directories = entries;
                files = entries;
              };
            }
          );
          default = { };
        };
      };
    };
}
