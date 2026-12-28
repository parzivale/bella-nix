{ inputs }:
{
  config,
  lib,
  pkgs,
  modules,
  ...
}:
let
  path = ./ssh_host_ed25519_key.pub;
  key = if builtins.pathExists path then builtins.readFile path else "";
  user = config.constants.username;
in
{
  networking.hostName = "macbook";

  imports =
    (with inputs.self.modules.harmonix; [
      system
      secrets
      home-manager
      cli
      deployer
      deployable
      desktop
      remote-builder
      # hardware
      apple-silicon
      networkmanager
      ntpdate
      zswap
      # power
      upower
      poweralertd
      # device and session managers
      gardendevd
      sessiond
      # lid and power-button suspend, which elogind did
      acpid
      # system
      wireshark
      use-x86-builders
      # games
      bolt-launcher
    ])
    ++ [
      # FEX, below; binfmt_misc registration is its own harmonix module
      modules.binfmt

      # the brightness keys, below
      modules.sessiond-login1-proxy

      # sinit as PID 1 and harmonix-rc as the service manager, selected below. finit is always
      # loaded; these are not.
      modules.sinit
      modules.harmonix-rc
    ];

  # sinit with harmonix-rc boots this machine faster than finit. No notify, s6 or pidfile
  # readiness, a fixed respawn backoff, and no start or stop timeouts.
  init.sinit.enable = true;
  init.harmonix-rc.enable = true;

  # x86_64 binaries (e.g. Wine) through FEX
  boot.binfmt.registrations.fex-x86_64 = {
    interpreter = "${pkgs.fex-headless}/bin/FEXInterpreter";
    magicOrExtension = ''\x7fELF\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x3e\x00'';
    mask = ''\xff\xff\xff\xff\xff\xfe\xfe\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff'';
  };

  # 24GB on the persistent subvolume. harmonix mounts an existing swapfile and does not create one;
  # make it once with:
  #
  #   btrfs filesystem mkswapfile --size 24g /persistent/swapfile
  swapDevices = [
    {
      device = "/persistent/swapfile";
      priority = 1;
    }
  ];

  hardware.facter.reportPath = ./facter.json;
  age.rekey.hostPubkey = lib.mkIf (key != "") key;

  # Off in the VM: these drive hardware qemu lacks (speaker profile, Touch Bar display, a
  # graphical seat), so they would fail and restart in a loop.
  virtualisation.vmVariant.providers.services.units = {
    speakersafetyd.enable = false;
    tiny-dfr.enable = false;
    greetd.enable = false;
  };

  # The brightness keys below: nixpkgs' brightnessctl asks logind's SetBrightness, which
  # sessiond-login1-proxy answers for the active session through sessiond-backlight. No group.
  services.sessiond-login1-proxy.enable = true;

  # hci_bcm4377 does not survive s2idle: on resume the bluetooth core's Set Event Mask and Write
  # Scan Enable time out (2s each), stalling or hanging resume. Unload the driver after the lock
  # hook (1000) and load it back on resume, so no hci device exists across the sleep. `|| true`:
  # if something holds the module, suspend still goes ahead.
  providers.resumeAndSuspend.hooks = {
    bluetooth-down = {
      event = "suspend";
      priority = 1100;
      action = "${pkgs.kmod}/bin/modprobe -r hci_bcm4377 || true";
    };
    bluetooth-up = {
      event = "resume";
      action = "${pkgs.kmod}/bin/modprobe hci_bcm4377 || true";
    };
  };

  # Keep the speakers open when idle. Suspended, the next sound reopens the device and powers the
  # amps back up first, which eats the start of a short sound like a notification. Costs some
  # battery: the amps and asahi-audio's DSP keep running on silence.
  programs.pipewire.wireplumber.extraConfig."51-speakers-no-suspend" = {
    "monitor.alsa.rules" = [
      {
        # the device asahi-audio renames to RawSpeakers, by path: its rule (99) runs after this one
        matches = [ { "api.alsa.path" = "hw:AppleJ493,1"; } ];
        actions.update-props."session.suspend-timeout-seconds" = 0;
      }
    ];
  };

  home-manager.users.${user} = {
    home.stateVersion = "25.11";
    home.packages = [ pkgs.brightnessctl ];

      programs.niri.settings = {
        input = {
          touchpad.scroll-factor = 0.5;
          keyboard.xkb.layout = "es";
        };
        binds = {
          # the panel (apple-panel-bl), brightnessctl's default device
          "XF86MonBrightnessUp".action.spawn = [
            "brightnessctl"
            "set"
            "5%+"
          ];
          "XF86MonBrightnessDown".action.spawn = [
            "brightnessctl"
            "set"
            "5%-"
          ];

          # the keyboard backlight is the LED `kbd_backlight`
          "XF86KbdBrightnessUp".action.spawn = [
            "brightnessctl"
            "-d"
            "kbd_backlight"
            "set"
            "5%+"
          ];
          "XF86KbdBrightnessDown".action.spawn = [
            "brightnessctl"
            "-d"
            "kbd_backlight"
            "set"
            "5%-"
          ];
        };
      };
    };
}
