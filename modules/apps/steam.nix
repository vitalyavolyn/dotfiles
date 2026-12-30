{ ... }:

{
  den.aspects.steam = {
    nixos = { pkgs, ... }: {
      # provides /dev/ntsync, which proton uses for faster windows sync primitives
      boot.kernelModules = [ "ntsync" ];

      programs.steam = {
        enable = true;
        extraCompatPackages = [ pkgs.proton-ge-bin ];
      };
    };
    darwin.homebrew.casks = [ "steam" ];
  };
}
