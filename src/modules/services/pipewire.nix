{ inputs, ... }:
{
  flake.modules.nixos.pipewire = {
    services.pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      pulse.enable = true;
    };
  };

  # community-modules' pipewire and wireplumber, not harmonix's: they support `configPackages`,
  # which asahi-audio uses to ship its filters and routing. The two pairs cannot both be
  # imported.
  flake.modules.harmonix.pipewire =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      runtimeDir = "/run/user/${toString config.constants.uid}";

      # ALSA's mixer topology (alsa-ucm-conf-asahi on Apple Silicon), set on the units:
      # `environment.variables` only reaches login shells.
      environment = lib.optionalAttrs (config.environment.variables ? ALSA_CONFIG_UCM2) {
        inherit (config.environment.variables) ALSA_CONFIG_UCM2;
      };
    in
    {
      imports = [
        inputs.community-modules.nixosModules.pipewire
        inputs.self.modules.harmonix.user-services
        # device rules need a device manager, which the host picks
        inputs.self.modules.harmonix.device-manager
      ];

      # Without `enable` the module writes no /etc/pipewire or /etc/wireplumber, and asahi-audio's
      # filters (the speakers' crossover) are missing. `configPackages` comes from the asahi
      # sound module, forwarded by community-modules, so it is not set here: this module is also
      # on x86_64 hosts. LV2_PATH and LADSPA_PATH reach the units through pam_env.
      programs.pipewire = {
        enable = true;

        alsa = {
          enable = true;
          support32Bit = true;
        };

        wireplumber = {
          enable = true;
        };
      };

      # Started in the user's session tree. wireplumber and pipewire-pulse wait for pipewire's
      # socket to accept connections. None needs a display.
      providers.services.users.${config.constants.username}.units = {
        pipewire = {
          description = "multimedia service";
          type.service = {
            command = "${config.programs.pipewire.package}/bin/pipewire";
            readiness.waitFor.socket.path = "${runtimeDir}/pipewire-0";
          };
          inherit environment;
        };

        wireplumber = {
          description = "pipewire session manager";
          type.service.command = "${pkgs.wireplumber}/bin/wireplumber";
          requires = [ "pipewire" ];
          inherit environment;
        };

        pipewire-pulse = {
          description = "pulseaudio server on pipewire";
          type.service = {
            command = "${config.programs.pipewire.package}/bin/pipewire-pulse";
            readiness.waitFor.socket.path = "${runtimeDir}/pulse/native";
          };
          requires = [ "pipewire" ];
        };
      };
    };
}
