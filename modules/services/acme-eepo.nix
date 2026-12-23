{ inputs, ... }:

let
  inherit (inputs.self.lib.homelab) domain;
in
{
  den.aspects.acme-eepo.nixos = { config, ... }: {
    age.secrets.cloudflare-acme.file = ../../secrets/cloudflare-acme.age;

    security.acme = {
      acceptTerms = true;
      defaults.email = "i@vitalya.me";
      certs.${domain} = {
        group = "nginx";
        extraDomainNames = [ "*.${domain}" ];
        dnsProvider = "cloudflare";
        dnsResolver = "1.1.1.1:53";
        webroot = null;
        environmentFile = config.age.secrets.cloudflare-acme.path;
      };
    };
  };
}
