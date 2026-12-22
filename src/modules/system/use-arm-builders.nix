{ inputs, ... }:
let
  hostName = "macbook";
  hostKey = ../../hosts/harmonix/macbook/ssh_host_ed25519_key.pub;

  # The builder: `nix.buildMachines` (nixos) and `services.nix-daemon.buildMachines` (harmonix)
  # take the same submodule.
  machine = sshKey: {
    protocol = "ssh-ng";
    inherit hostName;
    sshUser = "nix-builder";
    inherit sshKey;
    systems = [ "aarch64-linux" ];
    maxJobs = 8;
    speedFactor = 100;
    supportedFeatures = [
      "nixos-test"
      "benchmark"
      "big-parallel"
      "kvm"
    ];
  };

  keyFile = ../../secrets/master/nix-builder/nix-builder-key.age;
in
{
  flake.modules.nixos.use-arm-builders =
    { config, ... }:
    {
      imports = [ inputs.self.modules.nixos.secrets ];

      programs.ssh.knownHosts.${hostName}.publicKey = builtins.readFile hostKey;

      age.secrets.nix-builder-key.rekeyFile = keyFile;

      nix.distributedBuilds = true;
      nix.settings.builders-use-substitutes = true;
      nix.buildMachines = [ (machine config.age.secrets.nix-builder-key.path) ];
    };

  flake.modules.harmonix.use-arm-builders =
    { config, modules, ... }:
    {
      imports = [
        inputs.self.modules.harmonix.secrets
        # the ssh client, for reaching the builder
        modules.ssh
        # the nix module enables the daemon, which reads `buildMachines`
        inputs.self.modules.harmonix.nix
      ];

      programs.ssh = {
        enable = true;
        knownHosts.${hostName}.publicKey = builtins.readFile hostKey;
      };

      age.secrets.nix-builder-key.rekeyFile = keyFile;

      services.nix-daemon = {
        distributedBuilds = true;
        settings.builders-use-substitutes = true;
        buildMachines = [ (machine config.age.secrets.nix-builder-key.path) ];
      };
    };
}
