{ inputs, ... }:
{
  flake.modules.nixos.kanidm =
    {
      config,
      pkgs,
      ...
    }:
    let
      kanidm_domain = config.constants.subDomains.kanidm;
      kanidm_port = config.constants.ports.kanidm;
      base_domain = config.constants.domain;
      username = config.constants.username;
      email = config.constants.email;
      certDir = "/var/lib/kanidm";
    in
    {
      imports = [
        inputs.self.modules.nixos.secrets
        inputs.self.modules.nixos.nginx
      ];

      age.secrets.kanidm-idm-admin-password = {
        rekeyFile = ../../../secrets/master/kanidm/idm-admin-password.age;
        owner = "kanidm";
      };

      systemd.services.kanidm-generate-cert = {
        wantedBy = [ "kanidm.service" ];
        before = [ "kanidm.service" ];
        unitConfig.ConditionPathExists = "!${certDir}/tls.crt";
        serviceConfig = {
          Type = "oneshot";
          User = "kanidm";
          ExecStart = pkgs.writeShellScript "kanidm-gen-cert" ''
            ${pkgs.openssl}/bin/openssl req -x509 -newkey rsa:4096 \
              -keyout ${certDir}/tls.key \
              -out ${certDir}/tls.crt \
              -not_after 99991231235959Z -nodes \
              -subj "/CN=${config.networking.hostName}"
          '';
        };
      };

      # kanidm 1.10 is end-of-life, which nixpkgs marks insecure, so it is permitted here.
      # Upgrading migrates the database in place with no way back: run
      # `kanidmd domain upgrade-check` and take a backup first. The next step is 1.11 (kanidm
      # cannot skip a minor). The exact version is named, so this goes stale on the next 1.10.x.
      permittedInsecurePackages = [ "kanidm-with-secret-provisioning-1.10.5" ];

      services.kanidm = {
        package = pkgs.kanidmWithSecretProvisioning_1_10;
        server = {
          enable = true;
          settings = {
            domain = base_domain;
            origin = "https://${kanidm_domain}";
            bindaddress = "0.0.0.0:${toString kanidm_port}";
            tls_chain = "${certDir}/tls.crt";
            tls_key = "${certDir}/tls.key";
          };
        };
        provision = {
          enable = true;
          idmAdminPasswordFile = config.age.secrets.kanidm-idm-admin-password.path;
          groups."admins".members = [ username ];
          persons.${username} = {
            displayName = username;
            mailAddresses = [ email ];
          };
        };
      };

      reverseProxy.${kanidm_domain} = {
        forceSSL = true;
        enableACME = true;
        quic = true;
        locations."/" = {
          proxyPass = "https://${config.networking.hostName}.${config.constants.tailscale_dns}:${toString kanidm_port}";
          extraConfig = "proxy_ssl_verify off;";
          proxyWebsockets = true;
        };
      };

      state.preserve.directories = [
        {
          directory = "/var/lib/kanidm";
          user = "kanidm";
          group = "kanidm";
        }
      ];
    };
}
