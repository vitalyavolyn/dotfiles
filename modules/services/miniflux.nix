{ inputs, ... }:

{
  den.aspects.miniflux.nixos = { config, ... }:
    let
      inherit (inputs.self.lib.homelab) urlFor;
    in
    {
      # Also holds OAUTH2_CLIENT_SECRET
      age.secrets.miniflux-admin.file = ../../secrets/miniflux-admin.age;

      services.miniflux = {
        enable = true;
        adminCredentialsFile = config.age.secrets.miniflux-admin.path;
        config = {
          WORKER_POOL_SIZE = "5";
          BASE_URL = urlFor "miniflux";
          OAUTH2_PROVIDER = "oidc";
          OAUTH2_CLIENT_ID = "fff95f26-63eb-435a-a3bb-e7317ac1ed3a";
          OAUTH2_REDIRECT_URL = "${urlFor "miniflux"}/oauth2/oidc/callback";
          OAUTH2_OIDC_DISCOVERY_ENDPOINT = urlFor "id";
          OAUTH2_OIDC_PROVIDER_NAME = "Pocket ID";
          LISTEN_ADDR = "0.0.0.0:${toString (inputs.self.lib.homelab.portFor "miniflux")}";
        };
      };
    };
}
