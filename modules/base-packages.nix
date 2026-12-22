{ ... }:

{
  den.aspects.base-packages.os = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      git
      vim
      wget
      curl
      htop
      dnsutils
      tree
      gnupg
      jq
      file
      ripgrep
    ];

    environment.variables.EDITOR = "vim";
    environment.variables.COMMA_CACHING = "1";

    programs.gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };

    programs.nix-index-database.comma.enable = true;
  };

  den.aspects.base-packages.nixos = { pkgs, ... }: {
    programs.gnupg.agent.pinentryPackage = pkgs.pinentry-curses;
  };
}
