{ inputs, ... }:
{
  # harmonix only: nixos always has systemd-udevd. A host imports this or `gardendevd`.
  #
  # eudev rather than mdevd or keventd: those use libudev-zero, which has no rules engine or hwdb,
  # and udisks2 and pipewire need the properties rules set.
  flake.modules.harmonix.udev = {
    # harmonix imports no device manager by default
    imports = [ inputs.harmonix.nixosModules.udev ];

    services.udev.enable = true;

    # eudev's 50-udev-default.rules hands rtc/ptp devices to a `clock` group
    # that systemd-sysusers would create elsewhere; nothing does on harmonix, so
    # udevd warns on every boot without it.
    users.groups.clock = { };
  };
}
