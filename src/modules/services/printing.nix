{ inputs, ... }:
{
  flake.modules.nixos.printing = {
    services.printing = {
      enable = true;

      # cups-browsed adds network printers automatically; avahi already advertises this host's.
      browsed.enable = false;

      drivers = [ ];
    };
  };

  flake.modules.harmonix.printing = {
    imports = [ inputs.community-modules.nixosModules.cups ];

    # `services.printing` over there, `services.cups` here - the community
    # module is named for the daemon rather than the task.
    #
    # No `browsed.enable = false` to match: that module runs cupsd and nothing
    # else, so there is no cups-browsed to turn off.
    services.cups = {
      enable = true;
      drivers = [ ];
    };
  };
}
