{ ... }:

{
  den.aspects.nginx.nixos = { ... }: {
    services.nginx = {
      enable = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      clientMaxBodySize = "100m";
      resolver.addresses = [ "100.100.100.100" ];
    };

    networking.firewall.allowedTCPPorts = [ 80 443 ];
  };
}
