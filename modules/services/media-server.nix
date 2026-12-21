{ inputs, ... }:

{
  den.aspects.media-server.nixos = { ... }:
    let
      inherit (inputs.self.lib.homelab) portFor;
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
        seerr = {
          enable = true;
          port = portFor "seerr";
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

      virtualisation.oci-containers.containers."whisper-asr" = {
        autoStart = true;
        image = "docker.io/onerahmet/openai-whisper-asr-webservice:latest";
        ports = [ "127.0.0.1:9000:9000" ];
        volumes = [ "/var/lib/whisper-asr:/root/.cache" ];
        environment = {
          ASR_ENGINE = "faster_whisper";
          ASR_MODEL = "small";
          ASR_QUANTIZATION = "int8";
          MODEL_IDLE_TIMEOUT = "300";
        };
      };

      users.users.plex.extraGroups = [ "video" "render" ];
      users.users.tdarr.extraGroups = [ "video" "render" ];
      users.users.jellyfin.extraGroups = [ "video" "render" ];

      users.groups.multimedia = {
        members = [ "vitalya" ];
      };

      systemd.tmpfiles.rules = [
        "d /mnt/media/tdarr-cache 0775 tdarr multimedia -"
        "d /var/lib/whisper-asr 0755 root root -"
      ];

      systemd.services.plex.serviceConfig.CPUWeight = 800;
      systemd.services.flaresolverr.serviceConfig.CPUWeight = 15;
      systemd.services.qbittorrent.serviceConfig.UMask = "0002";
      systemd.services.podman-whisper-asr = {
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
      };
      systemd.services.tdarr-node-local = {
        serviceConfig = {
          CPUWeight = 20;
          Nice = 10;
        };
      };
    };
}
