{
  # harmonix only: for modules whose device rules or libudev need a device manager. harmonix runs none by
  # default, and the host picks one, so this only checks that it did.
  flake.modules.harmonix.device-manager =
    { config, ... }:
    {
      assertions = [
        {
          assertion = config.providers.devices.backend != "none";
          message = "This host needs a device manager: import the `udev` or `gardendevd` module.";
        }
      ];
    };
}
