{ den, inputs, ... }:

{
  den.hosts.x86_64-linux.luxray.users.vitalya = { };

  den.aspects.luxray = {
    includes = with den.aspects; [
      base-linux
      avahi
      immich
      media-server
      home-assistant
      podman
      paperless
      paperless-concierge
      paperless-ai
      larapaper
      miniflux
      pocket-id
      beszel-agent
      cloudflared
      acme-eepo
      nginx
      tailscale
      claude-code
      claude-remote-control
      # codex-cli
      forgejo-runner
    ];

    nixos = { config, pkgs, ... }:
      let
        inherit (inputs.self.lib) homelab;
      in
      {
        environment.systemPackages = [ pkgs.python3 ];

        imports = with inputs.nixos-hardware.nixosModules; [
          ./hardware-configuration.nix
          ./dev-db.nix
          common-cpu-amd
          common-gpu-amd
          common-pc-ssd
        ];

        nix.daemonCPUSchedPolicy = "idle";

        services.postgresql.settings = {
          random_page_cost = 1.1;
          effective_io_concurrency = 200;
        };

        services.immich.mediaLocation = "/mnt/media/immich";
        services.home-assistant-container.volumes = [ "/mnt/media/home-assistant:/config" ];
        services.paperless.domain = homelab.domainFor "paperless";
        services.beszel.agent.environment.EXTRA_FILESYSTEMS = "/mnt/media";

        # x86_64 runner, kept separate from porygon's ARM runner so
        # amd64-only jobs (image publishing) can target it specifically.
        age.secrets.forgejo-runner-token.file = ../../secrets/forgejo-runner-token-shinx.age;
        services.forgejo-runner.instances.default.settings = {
          runner.labels = [
            "linux-amd64:docker://node:current"
          ];
          server.connections.default = {
            url = "${homelab.urlFor "git"}/";
            uuid = "cab4cdec-1bc9-47eb-9b0a-b5648b880184";
          };
        };

        age.secrets.paperless-concierge-env.file = ../../secrets/paperless-concierge-env.age;
        services.paperless-concierge.envFile = config.age.secrets.paperless-concierge-env.path;

        services.cloudflared.eepoTunnel = {
          tunnelId = "ce5aebf4-adc5-4c20-85e2-d086c3f79079";
          credentialsFile = config.age.secrets.cloudflared-credentials.path;
          ingress = homelab.cloudflareIngressFor "luxray";
        };

        services.nginx.virtualHosts = homelab.privateVirtualHostsFor "luxray";

        age.secrets.cloudflared-credentials.file = ../../secrets/cloudflared-credentials.age;

        networking = {
          networkmanager.enable = true;
          firewall.enable = false;
        };

        services.tailscale.router = {
          exitNode = true;
          advertiseRoutes = [ "192.168.0.0/16" ];
        };

        services.tailscale.driveShares.media = "/mnt/media/downloads";

        systemd.services = builtins.listToAttrs (map
          (name: {
            inherit name;
            value.unitConfig.RequiresMountsFor = [ "/mnt/media" ];
          })
          [
            "plex"
            "jellyfin"
            "sonarr"
            "radarr"
            "bazarr"
            "qbittorrent"
            "tdarr-server"
            "tdarr-node-local"
            "immich-server"
            "podman-homeassistant"
            "podman-paperless-ai"
          ]);

        system.stateVersion = "23.11";
      };

    homeManager.home.stateVersion = "23.11";
  };
}
