{ inputs, ... }:

{
  den.aspects.miniflux.nixos = { config, ... }:
    {
      age.secrets.miniflux-admin.file = ../../secrets/miniflux-admin.age;

      services.miniflux = {
        enable = true;
        adminCredentialsFile = config.age.secrets.miniflux-admin.path;
        config = {
          WORKER_POOL_SIZE = "5";
          LISTEN_ADDR = "0.0.0.0:${toString (inputs.self.lib.homelab.portFor "miniflux")}";
        };
      };
    };
}
