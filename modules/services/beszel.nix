{ inputs, ... }:

let
  inherit (inputs.self.lib.homelab) portFor urlFor;

  hubKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKleI9DGPRbm7uoQrahzT2wg1KEg2u84Yf1pq0rKLpqQ";
in
{
  den.aspects.beszel-hub.nixos = {
    services.beszel.hub = {
      enable = true;
      port = portFor "beszel";
      environment.APP_URL = urlFor "beszel";
    };
  };

  den.aspects.beszel-agent = {
    nixos = { lib, ... }: {
      services.beszel.agent = {
        enable = true;
        environment.KEY = hubKey;
        smartmon.enable = lib.mkDefault true;
      };
    };

    darwin = { pkgs, ... }: {
      launchd.user.agents.beszel-agent = {
        command = "${pkgs.beszel}/bin/beszel-agent";
        path = [ pkgs.macmon pkgs.smartmontools "/usr/bin" "/bin" "/usr/sbin" "/sbin" ];
        environment = {
          KEY = hubKey;
          GPU_COLLECTOR = "macmon";
        };
        serviceConfig = {
          KeepAlive = true;
          RunAtLoad = true;
        };
      };
    };
  };
}
