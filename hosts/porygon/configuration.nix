{ den, inputs, ... }:

{
  den.hosts.aarch64-linux.porygon.users.vitalya.baseHome.extras = false;

  den.aspects.porygon = {
    includes = with den.aspects; [
      base-linux
      xray
      dnstt
      tailscale
      foundry
      podman
      minecraft-terrafirmagreg
      forgejo
      forgejo-runner
      unbound
      acme-eepo
      nginx
      umami
      beszel-hub
      beszel-agent
      claude-code
      # codex-cli
    ];

    nixos = { lib, pkgs, ... }:
      let
        inherit (inputs.self.lib) homelab;
      in
      {
        imports = [ ./hardware-configuration.nix ];

        nix.daemonCPUSchedPolicy = "idle";

        services.xray = {
          directHost = homelab.domainFor "git";
          cdnHost = homelab.domainFor "static";
          extraPorts = [ 179 646 3784 3785 4784 5060 ];
          quicPorts = [ 443 3785 ];
          catchAllInterface = "enp0s3";
        };

        services.dnstt.domain = "t.${homelab.domain}";

        services.foundryvtt.hostName = homelab.domainFor "foundry";
        services.forgejo.stateDir = "/mnt/extra/forgejo";
        services.forgejo.settings.server = {
          DOMAIN = homelab.domainFor "git";
          ROOT_URL = "${homelab.urlFor "git"}/";
          SSH_DOMAIN = homelab.domainFor "git";
        };
        services.postgresql.dataDir = "/mnt/extra/postgresql";
        services.beszel.agent = {
          environment.EXTRA_FILESYSTEMS = "/mnt/extra";
          smartmon.enable = false;
        };

        services.forgejo-runner.instances.default.settings.server.connections.default = {
          url = "${homelab.urlFor "git"}/";
          uuid = "25cef5ae-6149-4f20-a99c-583761f9e08a";
        };

        services.unbound.eepoZone = {
          cloudflareNs = [ "108.162.194.108" "108.162.193.150" ]; # serenity + woz
          localData = homelab.privateDnsRecords;
          interfaces = [ homelab.nodes.porygon.tailnetIp ];
        };

        services.tailscale.router.exitNode = true;

        services.nginx.virtualHosts = lib.recursiveUpdate
          ({
            "porygon.vitalya.me" = {
              addSSL = true;
              enableACME = true;
              locations."/" = {
                return = "200 'hiiii :3'";
                extraConfig = "types { } default_type text/plain;";
              };
              locations."/cal/radarr" = {
                proxyPass = "${homelab.backendForService "porygon" "radarr"}/feed/v3/calendar/Radarr.ics";
              };
              locations."/cal/sonarr" = {
                proxyPass = "${homelab.backendForService "porygon" "sonarr"}/feed/v3/calendar/Sonarr.ics";
              };
            };
            "foundry.porygon.vitalya.me" = {
              addSSL = true;
              enableACME = true;
              locations."/" = { proxyPass = homelab.backendForService "porygon" "foundry"; proxyWebsockets = true; };
            };

            "${homelab.domain}" = {
              useACMEHost = homelab.domain;
              forceSSL = true;
              locations."/".return = "404";
            };
          }
          // (homelab.privateVirtualHostsFor "porygon")
          // (homelab.publicVirtualHostsFor "porygon"))
          {
            # Forgejo's container registry pushes image layers as chunked PATCH
            # requests that can exceed the global 100m cap, so nginx was
            # rejecting large layers with 413 before they reached Forgejo.
            "${homelab.domainFor "git"}".extraConfig = "client_max_body_size 0;";
          };

        programs.fish.enable = true;
        # alexander manages foundry
        users.users.sanyasuper2002 = {
          isNormalUser = true;
          extraGroups = [ "foundryvtt" "wheel" ];
          shell = pkgs.fish;
          createHome = true;
          openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFdbYRTexJEZuXoOUt6XazFoL1MNgGoV2muVujWvrRGk raido@starlight"
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMeWxlo7NgypRpXx5mjOgESmdfquy0ofICN6i29WTcf0"
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPYJ29XuKpoFlrWQVvQtqW+zL/KMTG+Epxm34v6TFls3 raido@moonlight"
          ];
        };

        networking = {
          firewall.enable = true;
        };

        system.stateVersion = "24.05";
      };

    homeManager.home.stateVersion = "24.05";
  };
}
