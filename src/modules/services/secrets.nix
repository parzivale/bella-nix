{ inputs, ... }:
let
  # The same secrets, rekeyed the same way, whichever class evaluates the host.
  # agenix-rekey's own module is class-neutral - it touches no systemd and no
  # activation scripts - so both classes import it directly; only the module
  # that installs the secrets at boot differs.
  rekey =
    { config, pkgs, ... }:
    {
      age.rekey = {
        masterIdentities = [
          ../../secrets/yubikey/yubikey_identity_usbc.pub
          ../../secrets/yubikey/yubikey_identity_usba.pub
        ];
        agePlugins = [ pkgs.age-plugin-fido2-hmac ];

        storageMode = "local";
        localStorageDir = ../../secrets/rekeyed/${config.networking.hostName};
      };
    };
in
{
  flake.modules.nixos.secrets =
    {
      config,
      pkgs,
      ...
    }:
    let
      user = config.constants.username;
    in
    {
      imports = [
        rekey
        inputs.self.modules.nixos.home-manager
        inputs.agenix.nixosModules.default
        inputs.agenix-rekey.nixosModules.default
      ];

      home-manager.users.${user}.home = {
        packages = with pkgs; [
          age
          age-plugin-fido2-hmac
        ];
      };

      systemd.services.agenix-install-secrets = {
        after = [ "preservation.target" ];
        requires = [ "preservation.target" ];
      };
    };

  flake.modules.finix.secrets =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      imports = [
        rekey

        # ryantm/agenix' nixos module ported onto `providers.services`: the
        # options and the install script are the same, the systemd unit is a
        # oneshot, which whatever reads a secret requires by name.
        inputs.community-modules.nixosModules.agenix

        # Unported, because it needs no port - it only computes where a rekeyed
        # secret lives and points `age.secrets.<name>.file` at it.
        inputs.agenix-rekey.nixosModules.default
      ];

      # No secrets in a VM: they are encrypted to the real host key, which a VM does not have and
      # must not be given (the store is world-readable). The install unit is replaced by one that
      # succeeds, so units requiring it still start, and reading a secret fails where it is read.
      # `age.secrets` stays declared, since its paths are used at evaluation.
      virtualisation.vmVariant.providers.services.units.agenix-install-secrets.type.oneshot.command =
        lib.mkForce (
          toString (
            pkgs.writeShellScript "agenix-install-secrets-vm" ''
              echo "[agenix] this is a virtual machine: no host key that can decrypt ${toString (builtins.length (builtins.attrNames config.age.secrets))} secret(s), so none are installed" >&2
            ''
          )
        );

      # `age.identityPaths` comes from `services.openssh.settings.HostKey`, which our openssh
      # module pins. The key is preserved state, so it must be in place before decrypting, even
      # with openssh off.
      state.preserve.units = [ "agenix-install-secrets" ];
    };
}
