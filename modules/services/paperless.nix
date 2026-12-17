{ inputs, ... }:

{
  den.aspects.paperless.nixos = { config, lib, pkgs, ... }: {
    age.secrets.paperless-password = {
      file = ../../secrets/paperless-password.age;
      owner = config.services.paperless.user;
      group = config.services.paperless.user;
    };

    # Host must set: settings.PAPERLESS_URL
    services.paperless = {
      enable = true;
      # them useless tests run forever
      package = lib.makeOverridable
        (args: (pkgs.paperless-ngx.override args).overridePythonAttrs { doCheck = false; })
        { };
      address = "0.0.0.0";
      port = inputs.self.lib.homelab.portFor "paperless";
      passwordFile = config.age.secrets.paperless-password.path;
      tesseractLanguages = null;
      settings = {
        PAPERLESS_ADMIN_USER = "vitalya";
        PAPERLESS_OCR_LANGUAGE = "rus+eng+kaz";
      };
    };
  };
}
