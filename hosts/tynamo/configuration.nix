{ den, inputs, ... }:

{
  den.hosts.x86_64-linux.tynamo.users.vitalya = { };

  den.aspects.tynamo = {
    includes = with den.aspects; [
      desktop-gnome
      tailscale
      beszel-agent
      dev
      spotify
      todoist
      qflipper
      messaging
      torrent
      helium
      minecraft
      krita
      streaming
      vlc
      steam-run
      claude-desktop
      # chatgpt-desktop
      steam
      sunshine
      logiops
      proxy-clients
    ];

    nixos = { pkgs, ... }:
      {
        imports = with inputs.nixos-hardware.nixosModules; [
          ./hardware-configuration.nix
          ./asus-rog-stuff.nix
          ./cpu-undervolt.nix
          common-cpu-amd
          common-pc-ssd
          common-pc-laptop
        ];

        programs.nix-ld.enable = true;

        services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";

        networking = {
          networkmanager.enable = true;
          firewall.enable = false;
        };

        environment.systemPackages = with pkgs; [
          android-tools
        ];

        # fix for Tailscale subnet routing conflicting with local network
        systemd.services.tailscale-local-route-fix = {
          description = "Ensure home LAN route takes precedence over tailscale subnet route";
          serviceConfig = {
            Type = "oneshot";
            LogLevelMax = "notice";
          };
          path = with pkgs; [ iproute2 gnugrep gnused ];
          script = ''
            set -eu
            ip addr show wlp6s0 | grep -q "192\.168\.3\." || exit 0
            TS_TABLE=$(ip route show table all | grep "100.100.100.100" | sed -n 's/.*table \([0-9]*\).*/\1/p' | head -1)
            [ -z "$TS_TABLE" ] && exit 0
            ip route replace 192.168.3.0/24 dev wlp6s0 table "$TS_TABLE"
          '';
        };

        systemd.timers.tailscale-local-route-fix = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnBootSec = "30s";
            OnUnitActiveSec = "20s";
          };
        };

        networking.networkmanager.dispatcherScripts = [{
          type = "basic";
          source = pkgs.writeText "tailscale-local-route" ''
            #!/bin/sh
            IFACE="$1"
            ACTION="$2"

            [ "$IFACE" = "wlp6s0" ] || exit 0

            case "$ACTION" in
              up)
                systemctl start --no-block tailscale-local-route-fix.service
                ;;
              down)
                TS_TABLE=$(ip route show table all | grep "100.100.100.100" | sed -n 's/.*table \([0-9]*\).*/\1/p' | head -1)
                [ -n "$TS_TABLE" ] && ip route del 192.168.3.0/24 dev wlp6s0 table "$TS_TABLE" 2>/dev/null || true
                exit 0
                ;;
            esac
          '';
        }];

        system.stateVersion = "25.05";
      };

    homeManager.home.stateVersion = "25.05";
  };
}
