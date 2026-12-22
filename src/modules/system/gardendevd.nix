{ inputs, ... }:
{
  # harmonix only: gardendevd as the device manager. A host imports this or `udev`. It reads the same
  # udev rules and hwdb, so the rules other modules ship keep working. Its libudev is
  # libudev-garden, which the programs harmonix builds against the device manager (niri, libinput,
  # pipewire, ...) use.
  #
  # Known issue: pipewire does not see hotplugged sound cards until it restarts.
  flake.modules.harmonix.gardendevd = {
    imports = [ inputs.harmonix.nixosModules.gardendevd ];

    services.gardendevd.enable = true;
  };
}
