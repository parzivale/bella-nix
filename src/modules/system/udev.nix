{ inputs, ... }:
{
  # finix only: nixos always has systemd-udevd. A host imports this or `gardendevd`.
  #
  # eudev rather than mdevd or keventd: those use libudev-zero, which has no rules engine or hwdb,
  # and udisks2 and pipewire need the properties rules set.
  flake.modules.finix.udev = {
    # finix imports no device manager by default
    imports = [ inputs.finix.nixosModules.udev ];

    services.udev.enable = true;

    # eudev's 50-udev-default.rules hands rtc/ptp devices to a `clock` group
    # that systemd-sysusers would create elsewhere; nothing does on finix, so
    # udevd warns on every boot without it.
    users.groups.clock = { };
  };
}
