{ config, inputs, lib, ... }:

{
  den.classes.embedded = { };

  den.schema.host = { config, ... }:
    lib.mkIf (config.class == "embedded") {
      intoAttr = [ "embeddedConfigurations" config.name ];
      instantiate = { modules, ... }:
        inputs.self.lib.mkEmbeddedSystem {
          pkgs = inputs.nixpkgs.legacyPackages.${config.system};
          armPkgs = inputs.nixpkgs-25-11.legacyPackages.${config.system}.pkgsCross.armv7l-hf-multiplatform;
          inherit modules;
        };
    };

  perSystem = { pkgs, ... }:
    lib.mkIf (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
      packages = lib.concatMapAttrs
        (name: sys: {
          ${name} = sys.config.system.build.image;
          "${name}-s6-rc" = sys.config.system.build.s6RcCompiled;
        })
        (config.flake.embeddedConfigurations or { });
    };
}
