{ ... }:

{
  den.aspects.minecraft-terrafirmagreg.nixos = { lib, config, ... }:
    let
      cfg = config.services.minecraft-terrafirmagreg;
      # Bump on new TFG releases: https://github.com/TerraFirmaGreg-Team/Modpack-Modern/releases
      # Forge version must match the release's docker.yml.
      packVersion = "0.13.18";
      forgeVersion = "47.4.13";
      port = 1350;
      voicePort = 24454;
    in
    {
      options.services.minecraft-terrafirmagreg.volumes = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "/mnt/extra/minecraft-terrafirmagreg/data:/data" ];
        description = "Volumes to mount (needs /data)";
      };

      config = {
        # Uses the official server pack instead of AUTO_CURSEFORGE: itzg's client-only
        # filter is wrong for this pack (keeps cubes-without-borders, drops wakes/particular).
        virtualisation.oci-containers.containers."minecraft-terrafirmagreg" = {
          autoStart = true;
          image = "docker.io/itzg/minecraft-server:java21";
          volumes = cfg.volumes;
          environment = {
            TZ = "America/New_York";
            EULA = "TRUE";
            TYPE = "FORGE";
            VERSION = "1.20.1";
            FORGE_VERSION = forgeVersion;
            GENERIC_PACKS = "TerraFirmaGreg-Modern-${packVersion}-serverpack";
            GENERIC_PACKS_SUFFIX = ".zip";
            GENERIC_PACKS_PREFIX = "https://github.com/TerraFirmaGreg-Team/Modpack-Modern/releases/download/${packVersion}/";
            SKIP_GENERIC_PACK_UPDATE_CHECK = "true";
            # Keep the pack's server.properties (TFC world type etc.)
            OVERRIDE_SERVER_PROPERTIES = "false";
            INIT_MEMORY = "4G";
            MAX_MEMORY = "8G";
            RCON_PASSWORD = "minecraft-terrafirmagreg";
            USE_AIKAR_FLAGS = "true";
          };
          ports = [
            "0.0.0.0:${toString port}:25565"
            "0.0.0.0:${toString voicePort}:${toString voicePort}/udp" # simple voice chat
          ];
          extraOptions = [
            "--hostname=minecraft-terrafirmagreg"
            "--health-cmd"
            "mc-health"
            "--health-interval"
            "60s"
            "--health-retries"
            "3"
            "--health-timeout"
            "10s"
            "--health-start-period"
            "20m"
            "--pull=newer"
          ];
        };

        networking.firewall.allowedTCPPorts = [ port ];
        networking.firewall.allowedUDPPorts = [ voicePort ];
      };
    };
}
