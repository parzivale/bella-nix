_: {
  flake.modules.nixos.lact = {
    services.lact.enable = true;

    state.preserve.directories = [ "/etc/lact" ];
  };

  # /etc/lact is preserved rather than `settings` set, so the daemon owns the file and the GUI
  # can write it.
  flake.modules.finix.lact =
    { modules, ... }:
    {
      imports = [ modules.lact ];

      services.lact.enable = true;

      state.preserve.directories = [ "/etc/lact" ];
      state.preserve.units = [ "lactd" ];
    };
}
