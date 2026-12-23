{ ... }:

{
  den.aspects.docker = {
    nixos = {
      virtualisation.docker = {
        enable = true;
        enableOnBoot = false;
        autoPrune.enable = true;
      };

      users.users.vitalya.extraGroups = [ "docker" ];
    };

    homeManager = { pkgs, ... }: {
      home.packages = with pkgs; [
        docker-compose
      ];
    };
  };
}
