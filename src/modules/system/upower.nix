{ inputs, ... }:
let
  # upower's settings, shared by both classes. The whole set: this file replaces upower's own, so
  # an omitted key falls back to a compiled-in default.
  settings = {
    EnableWattsUpPro = false;
    NoPollBatteries = true;
    IgnoreLid = false;
    UsePercentageForPolicy = true;
    PercentageLow = 20;
    PercentageCritical = 5;
    PercentageAction = 2;
    TimeLow = 1200;
    TimeCritical = 300;
    TimeAction = 120;
    AllowRiskyCriticalPowerAction = false;
    CriticalPowerAction = "PowerOff";
  };
in
{
  flake.modules.nixos.upower = {
    services.upower = {
      enable = true;
      noPollBatteries = settings.NoPollBatteries;
      criticalPowerAction = settings.CriticalPowerAction;
    };
  };

  flake.modules.harmonix.upower =
    { modules, ... }:
    {
      imports = [
        modules.upower
        # harmonix leaves device management off; this module's rules go nowhere
        # without it. The host picks one; no nixos counterpart.
        inputs.self.modules.harmonix.device-manager
      ];

      services.upower = {
        enable = true;
        settings.UPower = settings;
      };
    };
}
