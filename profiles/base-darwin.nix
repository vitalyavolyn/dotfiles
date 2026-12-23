{ den, inputs, ... }:

{
  den.aspects.base-darwin = {
    includes = with den.aspects; [
      base-home
      base-packages
      zsh
      nix
      darwin
      brew
      fonts
    ];

    darwin = { pkgs, ... }: {
      imports = with inputs; [
        nix-homebrew.darwinModules.nix-homebrew
        nix-index-database.darwinModules.nix-index
        agenix.darwinModules.default
        mac-app-util.darwinModules.default
      ];

      environment.systemPackages = [
        inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.agenix
        pkgs.ghostty-bin.terminfo
        pkgs.openssh
      ];

      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
      };

      programs.nh.flake = "/Users/vitalya/dotfiles";
    };

    homeManager.imports = [ inputs.mac-app-util.homeManagerModules.default ];
  };
}
