{ inputs, ... }:
{
  # harmonix only: acpid, suspending when the lid closes (on power or not) or the power button is
  # pressed. For a host without (e)logind's handling of both, as under `sessiond`. acpid reads them
  # from ACPI events or, where there is no ACPI (Apple Silicon: the "Apple SMC power/lid events"
  # input device), from the input layer. Holding the power button still powers off in firmware.
  #
  # Both suspend through zzz, which runs the `providers.resumeAndSuspend.hooks` and syncs first.
  flake.modules.harmonix.acpid =
    { config, lib, ... }:
    let
      zzz = lib.getExe config.programs.zzz.package;
    in
    {
      imports = [
        inputs.harmonix.nixosModules.acpid
        inputs.harmonix.nixosModules.zzz
      ];

      programs.zzz.enable = true;

      services.acpid = {
        enable = true;

        handlers.lid = {
          event = "button/lid.*";
          action = ''
            case "$1" in
              *close*) ${zzz} -z ;;
            esac
          '';
        };

        handlers.power = {
          event = "button/power.*";
          action = "${zzz} -z";
        };
      };
    };
}
