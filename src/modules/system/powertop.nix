_: {
  flake.modules.nixos.powertop = {
    powerManagement.powertop.enable = true;
  };

  # finix keeps this under `services`, with tlp and thermald. A host opts out with
  # `services.powertop.enable = lib.mkForce false` (nixos: `powerManagement.powertop.enable`).
  flake.modules.finix.powertop =
    { modules, ... }:
    {
      imports = [ modules.powertop ];
      services.powertop.enable = true;
    };
}
