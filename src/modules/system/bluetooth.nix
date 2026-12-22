{ inputs, ... }:
{
  flake.modules.nixos.bluetooth = {
    hardware.bluetooth.enable = true;
    hardware.bluetooth.powerOnBoot = true;

    state.preserve.directories = [ "/var/lib/bluetooth" ];
  };

  flake.modules.harmonix.bluetooth =
    { modules, ... }:
    {
      imports = [
        modules.bluetooth
        # harmonix leaves device management off; this module's rules go nowhere
        # without it. The host picks one; no nixos counterpart.
        inputs.self.modules.harmonix.device-manager
      ];

      # `powerOnBoot` is nixpkgs' name for bluez's `Policy.AutoEnable`, which
      # harmonix's module already defaults on.
      services.bluetooth.enable = true;

      state.preserve.directories = [ "/var/lib/bluetooth" ];
    };
}
