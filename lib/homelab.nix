{ lib }:

let
  domain = "eepo.boo";
  tailnetName = "ewe-lizard.ts.net";

  nodes = {
    applin.tailnetIp = "100.86.54.113";
    porygon.tailnetIp = "100.114.242.59";
    luxray.tailnetIp = "100.68.131.102";
  };

  # Every service gets private DNS and a tailnet-only proxy on its node.
  # `exposures` adds optional ingress through Porygon (`public`) or the
  # Cloudflare tunnel on Luxray (`cloudflare`).
  services = {
    foundry = {
      node = "porygon";
      port = 30000;
      backendPath = "/";
      exposures = [ "public" ];
    };
    git = {
      node = "porygon";
      port = 3002;
      exposures = [ "public" ];
    };

    ha = {
      node = "luxray";
      # Fixed by Home Assistant's host-networked container setup.
      port = 8123;
      exposures = [ "cloudflare" ];
    };
    plex = {
      node = "luxray";
      # Fixed upstream; the NixOS module has no port option.
      port = 32400;
    };
    immich = {
      node = "luxray";
      port = 2283;
    };
    paperless = {
      node = "luxray";
      port = 28981;
    };
    jellyfin = {
      node = "luxray";
      # Fixed upstream; the NixOS module has no port option.
      port = 8096;
    };
    sonarr = {
      node = "luxray";
      port = 8989;
    };
    radarr = {
      node = "luxray";
      port = 7878;
    };
    prowlarr = {
      node = "luxray";
      port = 9696;
    };
    bazarr = {
      node = "luxray";
      port = 6767;
    };
    seerr = {
      node = "luxray";
      port = 5055;
      exposures = [ "cloudflare" ];
    };
    tdarr = {
      node = "luxray";
      port = 8265;
    };
    torrent = {
      node = "luxray";
      port = 8080;
    };
    paperless-ai = {
      node = "luxray";
      port = 3000;
    };
    trmnl = {
      node = "luxray";
      port = 4567;
      exposures = [ "cloudflare" ];
    };
    miniflux = {
      node = "luxray";
      port = 8401;
      exposures = [ "cloudflare" ];
    };
    id = {
      node = "luxray";
      port = 1411;
      exposures = [ "cloudflare" ];
    };
    beszel = {
      node = "porygon";
      port = 8090;
    };
    umami = {
      node = "porygon";
      port = 3004;
      exposures = [ "public" ];
    };
  };

  domainFor = name: "${name}.${domain}";
  urlFor = name: "https://${domainFor name}";
  portFor = name: services.${name}.port;

  backendFor = localNode: service:
    let
      host =
        if service.node == localNode
        # not localhost so it doesn't resolve to ipv6. some services bind only to ipv4
        then "127.0.0.1"
        else nodes.${service.node}.tailnetIp;
    in
    "http://${host}:${toString service.port}${service.backendPath or ""}";

  backendForService = localNode: name: backendFor localNode services.${name};

  servicesOn = node: lib.filterAttrs
    (_: service: service.node == node)
    services;

  servicesWithExposure = exposure: lib.filterAttrs
    (_: service: builtins.elem exposure (service.exposures or [ ]))
    services;

  publicVirtualHost = backend: {
    useACMEHost = domain;
    forceSSL = true;
    locations."/" = { proxyPass = backend; proxyWebsockets = true; };
  };

  privateVirtualHost = backend: publicVirtualHost backend // {
    extraConfig = "allow 100.64.0.0/10; deny all;";
  };
in
{
  inherit domain tailnetName nodes services domainFor urlFor portFor backendForService;

  privateVirtualHostsFor = node: lib.mapAttrs'
    (name: service:
      lib.nameValuePair (domainFor name) (privateVirtualHost (backendFor node service)))
    (servicesOn node);

  publicVirtualHostsFor = edgeNode: lib.mapAttrs'
    (name: service:
      lib.nameValuePair (domainFor name) (publicVirtualHost (backendFor edgeNode service)))
    (servicesWithExposure "public");

  cloudflareIngressFor = edgeNode: lib.mapAttrs'
    (name: service:
      lib.nameValuePair (domainFor name) (backendFor edgeNode service))
    (servicesWithExposure "cloudflare");

  privateDnsRecords = lib.mapAttrsToList
    (name: service:
      let ip = nodes.${service.node}.tailnetIp;
      in ''"${domainFor name}. IN A ${ip}"'')
    services;
}
