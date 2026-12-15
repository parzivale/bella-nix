_: {
  # `reverseProxy.<host>` is an alias for `services.nginx.virtualHosts.<host>`,
  # so a service can declare its own vhost without naming nginx. nginx.nix imports it.
  flake.modules.nixos.reverse-proxy =
    { options, ... }:
    {
      options.reverseProxy = options.services.nginx.virtualHosts;
    };
}
