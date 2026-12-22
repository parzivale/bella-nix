_: {
  # An Asahi install: macOS owns the rest of the disk.
  #
  # `noCheck`: without an initrd, nothing can fsck these before they are mounted. Use
  # `btrfs scrub` on the running machine.
  fileSystems = {
    "/persistent" = {
      device = "PARTUUID=ed22f578-db65-4ea0-bb26-8a195aa5052d";
      neededForBoot = true;
      noCheck = true;
      fsType = "btrfs";
      options = [ "subvol=persistent" ];
    };

    "/nix" = {
      device = "PARTUUID=ed22f578-db65-4ea0-bb26-8a195aa5052d";
      neededForBoot = true;
      noCheck = true;
      fsType = "btrfs";
      options = [ "subvol=nix" ];
    };

    "/" = {
      device = "none";
      fsType = "tmpfs";
      options = [
        "defaults"
        "size=6G"
        "mode=755"
      ];
    };

    "/boot" = {
      # `PARTUUID=`, not /dev/disk/by-partuuid/: without an initrd, filesystems are mounted
      # before udev creates that symlink. libblkid reads `PARTUUID=` from the partition table.
      #
      # limine-install finds the ESP through the /boot mount, so /boot must be mounted.
      device = "PARTUUID=8a5dc817-ca90-4ec5-9e27-7e8c2f18aaa0";
      fsType = "vfat";
      options = [
        "fmask=0077"
        "dmask=0077"
        # the root is a tmpfs, so the mount point must be created
        "X-mount.mkdir"
      ];
    };
  };
}
