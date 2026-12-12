{ inputs, ... }:

{
  den.aspects.media-server.nixos = { pkgs, ... }:
    let
      inherit (inputs.self.lib.homelab) portFor;
      plexJellyfinSync = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.plex-jellyfin-sync;
    in
    {
      services = {
        plex = { enable = true; group = "multimedia"; };
        jellyfin = { enable = true; group = "multimedia"; };
        radarr = {
          enable = true;
          group = "multimedia";
          settings.server.port = portFor "radarr";
        };
        sonarr = {
          enable = true;
          group = "multimedia";
          settings.server.port = portFor "sonarr";
        };
        bazarr = {
          enable = true;
          group = "multimedia";
          settings.general.port = portFor "bazarr";
        };
        prowlarr = {
          enable = true;
          settings.server.port = portFor "prowlarr";
        };
        flaresolverr.enable = true;
        qbittorrent = {
          enable = true;
          group = "multimedia";
          webuiPort = portFor "torrent";
          torrentingPort = 6881;
        };
        tdarr = {
          enable = true;
          group = "multimedia";
          libraryDir = [
            "/mnt/media/downloads/complete/movies"
            "/mnt/media/downloads/complete/tvshows"
            "/mnt/media/tdarr-cache"
          ];
          server = {
            webUIPort = portFor "tdarr";
            serverPort = 8266;
          };
          nodes.local = {
            priority = 10;
            workers = {
              transcodeGPU = 1;
              transcodeCPU = 1;
              healthcheckCPU = 1;
              healthcheckGPU = 0;
            };
          };
        };
      };

      users.users.tdarr.extraGroups = [ "video" "render" ];

      users.groups.multimedia = {
        members = [ "vitalya" ];
      };

      systemd.tmpfiles.rules = [
        "d /mnt/media/tdarr-cache 0775 tdarr multimedia -"
      ];

      systemd.services.plex.serviceConfig.CPUWeight = 800;
      systemd.services.flaresolverr.serviceConfig.CPUWeight = 15;
      systemd.services.qbittorrent.serviceConfig.UMask = "0002";
      systemd.services.tdarr-node-local = {
        environment.LIBVA_DRIVER_NAME = "iHD";
        serviceConfig = {
          CPUWeight = 20;
          Nice = 10;
        };
      };

      environment.systemPackages = [ plexJellyfinSync ];

      systemd.services.plex-jellyfin-sync = {
        description = "Sync watched state between Plex and Jellyfin";
        after = [ "plex.service" "jellyfin.service" ];
        wants = [ "plex.service" "jellyfin.service" ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${plexJellyfinSync}/bin/plex-jellyfin-sync";
        };
      };

      systemd.timers.plex-jellyfin-sync = {
        description = "Periodic Plex/Jellyfin watched state sync";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "2min";
          OnUnitActiveSec = "5min";
          Unit = "plex-jellyfin-sync.service";
        };
      };
    };
}
