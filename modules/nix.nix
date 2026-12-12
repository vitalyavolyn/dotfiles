{ ... }:

let
  common = {
    nix = {
      gc.options = "--delete-older-than 7d";
      settings = {
        experimental-features = [ "nix-command" "flakes" ];
      };
      optimise.automatic = true;
      channel.enable = false;
    };

    nixpkgs.config.allowUnfree = true;
    nixpkgs.config.nvidia.acceptLicense = true;
  };
in
{
  den.aspects.nix = {
    os = common;

    nixos = {
      programs.nh = {
        enable = true;
        clean.enable = true;
        clean.extraArgs = "--keep-since 7d --keep 3";
      };

      nix.gc = {
        automatic = false;
        dates = "weekly";
      };
    };

    darwin = {
      nix.gc = {
        automatic = true;
        interval = {
          Weekday = 0;
          Hour = 0;
          Minute = 0;
        };
      };
    };
  };
}
