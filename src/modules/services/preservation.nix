{ inputs, ... }:
{
  # The NixOS implementation of `state.preserve`: everything modules have
  # contributed lands under /persistent, on top of the baseline below. Those
  # baseline entries stay here rather than in `state.preserve` because they are
  # systemd's own state — nothing another class would want to inherit.
  flake.modules.nixos.preservation =
    { config, lib, ... }:
    {
      imports = [
        inputs.preservation.nixosModules.preservation
      ];

      systemd.services.systemd-machine-id-commit = {
        unitConfig.ConditionPathIsMountPoint = [
          ""
          "/persistent/etc/machine-id"
        ];
        serviceConfig.ExecStart = [
          ""
          "systemd-machine-id-setup --commit --root /persistent"
        ];
      };

      preservation = {
        enable = true;
        preserveAt."/persistent" = {
          directories = [
            "/etc/secureboot"
            "/var/lib/fprint"
            "/var/lib/fwupd"
            "/var/lib/libvirt"
            "/var/lib/power-profiles-daemon"
            "/var/lib/systemd/coredump"
            "/var/lib/systemd/rfkill"
            "/var/lib/systemd/timers"
            "/var/log"
            {
              directory = "/var/lib/nixos";
              inInitrd = true;
            }
          ]
          ++ config.state.preserve.directories;
          files = [
            {
              file = "/etc/machine-id";
              inInitrd = true;
            }
            {
              file = "/etc/ssh/ssh_host_ed25519_key";
              how = "symlink";
              configureParent = true;
              inInitrd = true;

              # 0600: preservation defaults files to 0644 and resets the mode every boot, and
              # sshd refuses a readable key.
              mode = "0600";
            }
            {
              file = "/etc/ssh/ssh_host_ed25519_key.pub";
              how = "symlink";
              configureParent = true;
              inInitrd = true;
            }
            {
              file = "/var/lib/systemd/random-seed";
              how = "symlink";
              inInitrd = true;
              configureParent = true;

              # 0600, as for the host key: a readable seed is worse than none
              mode = "0600";
            }
          ]
          ++ config.state.preserve.files;

          users = lib.mapAttrs (_: user: {
            inherit (user) directories files;
          }) config.state.preserve.users;
        };
      };
    };

  # The finix implementation of the same contract. `state.preserve` is
  # class-neutral by construction, so what a module asked to keep is already
  # here; only the baseline differs, because the baseline is whatever the init
  # and its services leave lying around.
  flake.modules.finix.preservation =
    { config, lib, ... }:
    {
      imports = [ inputs.community-modules.nixosModules.preservation ];

      preservation = {
        enable = true;
        preserveAt."/persistent" = {
          directories = [
            "/var/log"
          ]
          ++ config.state.preserve.directories;

          files = [
            # The machine id. dbus generates it here, and /etc/machine-id is a tmpfiles symlink
            # to this file.
            "/var/lib/dbus/machine-id"
          ]
          ++ config.state.preserve.files;

          users = lib.mapAttrs (_: user: {
            inherit (user) directories files;
          }) config.state.preserve.users;
        };
      };

      # Without an initrd, preserved state is put in place by units while others start, so its
      # users wait for them by name: `state.preserve.units`, plus syslogd (/var/log), dbus (the
      # machine id), the greeter and home-manager activation (home directories). With an initrd
      # this is empty.
      #
      # Names are checked against the option that creates each unit, not with `lib.present`,
      # which would make the unit set depend on itself.
      providers.services.units =
        let
          users = lib.attrNames config.state.preserve.users;

          waiting = lib.unique (
            lib.optional config.services.sysklogd.enable "syslogd"
            ++ lib.optional config.services.dbus.enable "dbus"
            ++ lib.optional (users != [ ] && config.services.greetd.enable or false) "greetd"
            ++ map (user: "hm-activate-${user}") (
              lib.filter (user: config.home-manager.users or { } ? ${user}) users
            )
            ++ config.state.preserve.units
          );
        in
        lib.mkIf (config.preservation.units != [ ]) (
          lib.genAttrs waiting (_: {
            requires = config.preservation.units;
          })
        );

      # No counterpart to the nixos side's initrd systemd or machine-id-commit, which are
      # systemd's. The ssh host key is preserved by the openssh module.
    };
}
