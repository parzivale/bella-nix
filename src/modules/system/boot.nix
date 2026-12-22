_:
let
  # Generations kept in the menu. The macbook's ESP is 476M and each generation adds about 38M
  # (kernel and initrd); on a full ESP the limine installer fails while reporting success.
  generations = 6;
in
{
  # nixos boots with systemd-boot, harmonix with limine. Both use EFI, keep the same number of
  # generations and leave EFI variables alone, so the firmware finds the loader on the ESP.
  flake.modules.nixos.boot = {
    boot.loader.systemd-boot = {
      enable = true;
      configurationLimit = generations;
    };
  };

  flake.modules.harmonix.boot =
    { modules, ... }:
    {
      imports = [
        modules.limine
        # for `services.nix-daemon.package`, which limine's installer runs nix with; `nix`
        # enables the daemon
        modules.nix-daemon
      ];

      programs.limine = {
        enable = true;

        maxGenerations = generations;

        # `efiInstallAsRemovable` follows `boot.loader.efi.canTouchEfiVariables` (false), so limine
        # installs to the removable path, as systemd-boot does on nixos. Either class boots, and
        # nothing writes NVRAM.
      };
    };
}
