{ inputs, ... }:

{
  den.aspects.pocket-id.nixos = { config, ... }:
    let
      inherit (inputs.self.lib.homelab) portFor urlFor;
    in
    {
      age.secrets.pocket-id-encryption-key.file = ../../secrets/pocket-id-encryption-key.age;

      services.pocket-id = {
        enable = true;
        credentials.ENCRYPTION_KEY = config.age.secrets.pocket-id-encryption-key.path;
        settings = {
          # Passkeys are bound to this domain, changing it breaks them.
          APP_URL = urlFor "id";
          HOST = "127.0.0.1";
          PORT = portFor "id";
          TRUST_PROXY = true;
          ANALYTICS_DISABLED = true;
        };
      };
    };
}
