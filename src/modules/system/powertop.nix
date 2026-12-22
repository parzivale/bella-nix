_: {
  flake.modules.nixos.powertop = {
    powerManagement.powertop.enable = true;
  };

  # harmonix keeps this under `services`, with tlp and thermald. A host opts out with
  # `services.powertop.enable = lib.mkForce false` (nixos: `powerManagement.powertop.enable`).
  flake.modules.harmonix.powertop =
    { modules, ... }:
    {
      imports = [ modules.powertop ];
      services.powertop.enable = true;
    };
}
