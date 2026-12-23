{ ... }:

{
  den.aspects.home-assistant.nixos = { lib, config, ... }:
    let
      cfg = config.services.home-assistant-container;
    in
    {
      options.services.home-assistant-container.volumes = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        description = "Volumes to mount (needs /config)";
      };

      options.services.home-assistant-container.addDbusVolume = lib.mkOption {
        type = lib.types.bool;
        description = "D-Bus is optional but required if you plan to use the Bluetooth integration";
        default = true;
      };

      config = {
        environment.etc."home-assistant-patches/start.sh" = {
          source = ./start.sh;
          mode = "0755";
        };

        virtualisation.oci-containers.containers."homeassistant" = {
          volumes = cfg.volumes ++ lib.optionals cfg.addDbusVolume [ "/run/dbus:/run/dbus:ro" ] ++ [ "/etc/home-assistant-patches:/patches:ro" ];
          environment.TZ = config.time.timeZone;
          image = "ghcr.io/home-assistant/home-assistant:stable";
          pull = "newer";
          networks = [ "host" ];
          capabilities = {
            NET_ADMIN = true;
            NET_RAW = true;
          };
          extraOptions = [
            "--cgroups=split"
          ];
          entrypoint = "/patches/start.sh";
        };

        networking.firewall.allowedTCPPorts = [ 8123 ];
      };
    };
}
