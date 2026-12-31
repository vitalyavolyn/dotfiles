{ inputs, ... }:

{
  den.aspects.larapaper.nixos = { config, ... }:
    let
      stateDir = "/var/lib/larapaper";
    in
    {
      age.secrets.larapaper-env.file = ../../secrets/larapaper-env.age;

      systemd.tmpfiles.rules = [
        # Owned by uid/gid 82 to match the container's internal www-data user
        # (rootful podman maps container UIDs 1:1 to host UIDs).
        "d ${stateDir}/database 0770 82 82 -"
        "d ${stateDir}/storage 0770 82 82 -"
      ];

      virtualisation.oci-containers.containers."larapaper" = {
        image = "ghcr.io/usetrmnl/larapaper:latest";
        pull = "newer";
        volumes = [
          "${stateDir}/database:/var/www/html/database/storage"
          "${stateDir}/storage:/var/www/html/storage/app/public/images/generated"
        ];
        environment = {
          APP_ENV = "production";
          APP_DEBUG = "false";
          APP_URL = inputs.self.lib.homelab.urlFor "trmnl";
          DB_CONNECTION = "sqlite";
          DB_DATABASE = "database/storage/database.sqlite";
          PHP_OPCACHE_ENABLE = "1";
          REGISTRATION_ENABLED = "0";
          # OIDC_CLIENT_SECRET is in larapaper-env
          OIDC_ENABLED = "true";
          OIDC_ENDPOINT = inputs.self.lib.homelab.urlFor "id";
          OIDC_CLIENT_ID = "eb24d3c4-2a1d-443d-a73d-a42155bf03ad";
          # Blade auto-disables once there are 2+ users.
          INSECURE_BLADE_ALLOW_PHP_EXECUTION = "true";
          # TLS is terminated upstream (Cloudflare tunnel / nginx); the
          # container only ever sees plain HTTP, so without these Laravel
          # generates http:// asset/URL links even on an https:// page.
          FORCE_HTTPS = "true";
          TRUSTED_PROXIES = "*";
        };
        ports = [ "127.0.0.1:${toString (inputs.self.lib.homelab.portFor "trmnl")}:8080" ];
        environmentFiles = [ config.age.secrets.larapaper-env.path ];
      };
    };
}
