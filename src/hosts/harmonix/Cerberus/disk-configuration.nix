_:
{
  disko.devices = {
    disk = {
      main = {
        device = "/dev/disk/by-id/" + builtins.readFile ./boot_disk;
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              type = "EF00";
              size = "1G";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                # The root is a tmpfs and /boot is mounted by `mount -a` after the initrd, so the
                # mount point must be created.
                mountOptions = [
                  "umask=0077"
                  "X-mount.mkdir"
                ];
              };
            };
            persistent = {
              size = "100%";
              content = {
                type = "btrfs";
                extraArgs = [ "-f" ]; # Override existing partition
                subvolumes = {
                  nix = {
                    mountOptions = [
                      "compress=zstd"
                      "discard=async"
                      "noatime"
                    ];
                    mountpoint = "/nix";
                  };
                  persistent = {
                    mountpoint = "/persistent";
                    mountOptions = [
                      "discard=async"
                      "compress=zstd"
                    ];
                  };
                };
              };
            };
          };
        };
      };
    };
    nodev."/" = {
      fsType = "tmpfs";
      mountOptions = [
        "defaults"
        "size=6G"
        "mode=755"
      ];
    };
  };

  # Preservation bind-mounts machine-id and the ssh host keys from /persistent in the initrd,
  # so it must be mounted there. disko does not set this.
  fileSystems."/persistent".neededForBoot = true;
}
