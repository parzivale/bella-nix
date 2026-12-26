_:
{
  config,
  lib,
  pkgs,
  modules,
  ...
}:
{
  imports = [
    # the hardware report (facter.json): initrd modules, firmware, graphics
    modules.facter

    # the Touch Bar
    modules.tiny-dfr
  ];

  # speakersafetyd runs in the user's session, so it starts after pipewire. Started together,
  # pipewire changes the card's sample rate while speakersafetyd reads it, and it panics.
  #
  # The driver keeps the speakers limited until speakersafetyd unlocks them, so with no session
  # the speakers are quiet, not unprotected.
  services.speakersafetyd.session = config.constants.username;

  # The group runs speakersafetyd with CAP_SYS_NICE. Without realtime scheduling it misses the
  # driver's unlock deadline under load, and the driver locks the speakers.
  users.users.${config.constants.username}.extraGroups = [ "speakersafetyd" ];

  # tiny-dfr creates its function keys through /dev/uinput, and cannot start without it
  hardware.uinput.enable = true;

  hardware.facter.reportPath = ./facter.json;

  hardware.asahi = {
    # explicit: asahi plans to stop enabling this by default
    enable = true;

    peripheralFirmwareDirectory = ./firmware;
  };

  # nixos spells this `boot.extraModprobeConfig`.
  programs.modprobe.extraConfig = ''
    options hid_apple
  '';
  boot.initrd.enable = false;

  # No transparent huge pages. With 16K pages they are 32M, too big for almost anything to use,
  # and having them on makes the kernel keep 11 pageblocks (16M each here) free for them:
  # min_free_kbytes 176M rather than ~16M.
  boot.kernelParams = [ "transparent_hugepage=never" ];

  # limine installs to the removable path, which U-Boot finds, so no boot entry is written
  boot.loader.efi.canTouchEfiVariables = false;

  hardware.console.keyMap = "es";

  # the media layer by default, with twelve keys
  services.tiny-dfr = {
    enable = true;

    settings = {
      MediaLayerDefault = true;

      # the bar's brightness follows the panel's
      AdaptiveBrightness = true;

      MediaLayerKeys = [
        {
          Icon = "brightness_low";
          Action = "BrightnessDown";
        }
        {
          Icon = "brightness_high";
          Action = "BrightnessUp";
        }
        {
          Icon = "mic_off";
          Action = "MicMute";
        }
        {
          Icon = "screenshot";
          Action = "Sysrq";
        }
        {
          Icon = "backlight_low";
          Action = "IllumDown";
        }
        {
          Icon = "backlight_high";
          Action = "IllumUp";
        }
        {
          Icon = "fast_rewind";
          Action = "PreviousSong";
        }
        {
          Icon = "play_pause";
          Action = "PlayPause";
        }
        {
          Icon = "fast_forward";
          Action = "NextSong";
        }
        {
          Icon = "volume_off";
          Action = "Mute";
        }
        {
          Icon = "volume_down";
          Action = "VolumeDown";
        }
        {
          Icon = "volume_up";
          Action = "VolumeUp";
        }
      ];
    };
  };

  # The icon for the Sysrq key above: tiny-dfr looks in /etc/tiny-dfr before its own share
  # directory, and `screenshot` is not one of the icons it ships.
  environment.etc."tiny-dfr/screenshot.svg".text = ''
    <svg xmlns="http://www.w3.org/2000/svg" height="48" viewBox="0 -960 960 960" width="48"><path fill="white" d="M80-560v-240q0-33 23.5-56.5T160-880h240v80H160v240H80ZM520-880h240q33 0 56.5 23.5T840-800v240h-80v-240H520v-80ZM80-400h80v240h240v80H160q-33 0-56.5-23.5T80-160v-240Zm680 0v240H520v80h240q33 0 56.5-23.5T840-160v-240h-80Z"/></svg>
  '';

  # tiny-dfr's seat rule puts the Touch Bar on its own seat, so the compositor leaves it to
  # tiny-dfr, but matches it by `name`, which only the parent input device has; libinput reads the
  # seat from the event node. elogind (and sessiond, through IMPORT{parent}) copy the seat down to
  # it, but gardendevd's IMPORT{parent} reads the parent's kernel uevent, not its rule-set
  # properties, so niri opens the bar as a touchscreen. ATTRS matches through the parents. Not a
  # structured rule: those match the device itself only, and set no properties.
  providers.devices.rules.packages = [
    (pkgs.writeTextDir "etc/udev/rules.d/99-touchbar-seat-event.rules" ''
      SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="Mac14,7 Touch Bar", ENV{ID_SEAT}="seat-touchbar"
    '')
  ];

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
