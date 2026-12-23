{ ... }:

{
  den.aspects.nginx.nixos = { ... }: {
    services.nginx = {
      enable = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      recommendedOptimisation = true;
      recommendedGzipSettings = true;
      clientMaxBodySize = "100m";
    };

    networking.firewall.allowedTCPPorts = [ 80 443 ];
  };
}
