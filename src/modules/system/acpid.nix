{ inputs, ... }:
{
  # finix only: acpid, suspending when the lid closes, on power or not. For a host without
  # (e)logind's lid handling, as under `sessiond`. acpid reads the lid from ACPI events or, where
  # there is no ACPI (Apple Silicon: the "Apple SMC power/lid events" input device), from the
  # input layer.
  flake.modules.finix.acpid = {
    imports = [ inputs.finix.nixosModules.acpid ];

    services.acpid = {
      enable = true;

      handlers.lid = {
        event = "button/lid.*";
        action = ''
          case "$1" in
            *close*) echo mem > /sys/power/state ;;
          esac
        '';
      };
    };
  };
}
