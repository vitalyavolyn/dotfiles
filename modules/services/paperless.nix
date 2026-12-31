{ inputs, ... }:

{
  den.aspects.paperless.nixos = { config, lib, pkgs, ... }: {
    age.secrets.paperless-password.file = ../../secrets/paperless-password.age;
    # PAPERLESS_SOCIALACCOUNT_PROVIDERS, contains the Pocket ID client secret
    age.secrets.paperless-oidc.file = ../../secrets/paperless-oidc.age;

    # Host must set: domain
    services.paperless = {
      enable = true;
      # them useless tests run forever
      package = lib.makeOverridable
        (args: (pkgs.paperless-ngx.override args).overridePythonAttrs { doCheck = false; })
        { };
      address = "0.0.0.0";
      port = inputs.self.lib.homelab.portFor "paperless";
      passwordFile = config.age.secrets.paperless-password.path;
      environmentFile = config.age.secrets.paperless-oidc.path;
      tesseractLanguages = null;
      settings = {
        PAPERLESS_ADMIN_USER = "vitalya";
        PAPERLESS_OCR_LANGUAGE = "rus+eng+kaz";
        PAPERLESS_APPS = "allauth.socialaccount.providers.openid_connect";
        PAPERLESS_SOCIALACCOUNT_ALLOW_SIGNUPS = false;
      };
    };
  };
}
