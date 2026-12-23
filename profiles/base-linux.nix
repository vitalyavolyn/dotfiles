{ den, inputs, ... }:

{
  den.aspects.base-linux = {
    includes = with den.aspects; [
      base-home
      base-packages
      zsh
      boot
      locale
      nix
      ssh-server
      fail2ban
    ];

    nixos = { pkgs, ... }: {
      imports = with inputs; [
        nix-index-database.nixosModules.nix-index
        agenix.nixosModules.default
      ];

      environment.systemPackages = [
        inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.agenix
        pkgs.ghostty.terminfo
      ];

      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
      };

      environment.variables = {
        FLAKE = "/etc/nixos";
        NH_FLAKE = "/etc/nixos";
      };

      zramSwap = {
        enable = true;
        memoryPercent = 50;
      };

      boot.kernel.sysctl = {
        "vm.swappiness" = 180;
        "vm.page-cluster" = 0;
        "vm.watermark_scale_factor" = 125;
        "vm.watermark_boost_factor" = 0;
        "net.core.default_qdisc" = "fq";
        "net.ipv4.tcp_congestion_control" = "bbr";
      };

      services.journald.settings.Journal.SystemMaxUse = "500M";
    };
  };
}
