{
  flake.modules.nixos.openssh =
    {
      lib,
      config,
      ...
    }:
    {
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = lib.mkDefault "no";
          AllowUsers = [ config.constants.username ];
        };

        generateHostKeys = true;

        hostKeys = [
          {
            path = "/etc/ssh/ssh_host_ed25519_key";
            type = "ed25519";
          }
        ];
      };
    };

  flake.modules.finix.openssh =
    {
      lib,
      config,
      modules,
      ...
    }:
    {
      imports = [ modules.openssh ];

      services.openssh = {
        enable = true;

        # Where NixOS looks by default, plus the user module's key file - it
        # writes /etc/ssh/authorized_keys.d/<name> the way nixos does, and
        # sshd has to be told to read it.
        settings.AuthorizedKeysFile = [
          ".ssh/authorized_keys"
          "/etc/ssh/authorized_keys.d/%u"
        ];

        # finix generates into /var/lib/sshd by default. Point it at the path the
        # nixos side uses, so a host key lives in the same place whichever class
        # evaluates the host - which keeps the preservation entry and the agenix
        # identity identical across both.
        hostKeyPath = "/etc/ssh/ssh_host_ed25519_key";

        # finix's settings are sshd_config keys with a freeform type, and
        # nixpkgs' are the same names, so the four carry over unchanged.
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = lib.mkDefault "no";
          AllowUsers = [ config.constants.username ];
        };
      };

      # No `generateHostKeys`/`hostKeys`: finix generates the key, at `hostKeyPath`.
      #
      # Wait for the preserved key, or ssh-keygen generates a new one.
      state.preserve.units = [
        "ssh-keygen"
        "sshd"
      ];

      # with a mode: preservation would otherwise reset the key to 0644 every boot, and sshd
      # refuses a readable key
      state.preserve.files = [
        {
          file = "/etc/ssh/ssh_host_ed25519_key";
          mode = "0600";
        }
      ];
    };
}
