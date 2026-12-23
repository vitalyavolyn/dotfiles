{ inputs, ... }:

{
  den.aspects.umami.nixos = { config, ... }:
    {
      age.secrets.umami-app-secret.file = ../../secrets/umami-app-secret.age;

      services.umami = {
        enable = true;
        settings = {
          APP_SECRET_FILE = config.age.secrets.umami-app-secret.path;
          HOSTNAME = "0.0.0.0";
          PORT = inputs.self.lib.homelab.portFor "umami";
          DISABLE_TELEMETRY = true;
        };
      };
    };
}
