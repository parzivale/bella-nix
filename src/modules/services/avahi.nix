{
  flake.modules.nixos.avahi = {
    services.avahi = {
      enable = true;
      nssmdns4 = true;
      settings.publish = {
        disable-publishing = false;
        disable-user-service-publishing = false;
        publish-addresses = true;
        publish-domain = true;
      };
    };
  };

  flake.modules.harmonix.avahi =
    { modules, ... }:
    {
      imports = [ modules.avahi ];

      services.avahi = {
        enable = true;

        # nixpkgs' `publish` submodule is a convenience over avahi-daemon.conf's
        # [publish] section; harmonix takes the file's own keys, so the same four
        # choices are spelled the way avahi reads them. Strings rather than
        # booleans: the ini generator would write `true`, and avahi wants `yes`.
        settings.publish = {
          disable-publishing = "no";
          disable-user-service-publishing = "no";
          publish-addresses = "yes";
          publish-domain = "yes";
        };
      };

      # No `nssmdns4`: harmonix's /etc/nsswitch.conf has no option to extend it. avahi advertises
      # the host, but glibc does not resolve .local names.
    };
}
