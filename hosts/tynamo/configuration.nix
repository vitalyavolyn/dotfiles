{ den, inputs, ... }:

{
  den.hosts.x86_64-linux.tynamo.users.vitalya = { };

  den.aspects.tynamo = {
    includes = with den.aspects; [
      desktop-gnome
      tailscale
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
      chatgpt-desktop
      steam
      sunshine
      logiops
      modrinth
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

        # Reduce NVMe read-ahead from 128 KB to 8 KB to avoid page-cache churn
        # and read amplification when running large mmapped LLMs on 16 GB RAM.
        services.udev.extraRules = ''
          ACTION=="add|change", KERNEL=="nvme[0-9]n[0-9]", ATTR{queue/read_ahead_kb}="8"
        '';

        networking = {
          networkmanager.enable = true;
          firewall.enable = false;
        };

        environment.systemPackages = with pkgs; [
          android-tools
        ];

        # Fix for Tailscale subnet routing conflicting with local network.
        # A Tailscale subnet-routing peer advertises 192.168.0.0/16 into
        # Tailscale's own routing table, which the "from all lookup <table>"
        # ip-rule checks *before* the main table - so replies to devices on the
        # home LAN get routed into the tailscale0 tunnel and silently vanish
        # instead of going out over WiFi. Adding a more specific /24 route
        # for the home subnet into that same table fixes it via
        # longest-prefix-match. Only applies when wlp6s0 has a
        # 192.168.3.x address (i.e. at home).
        #
        # A timer re-applies this periodically because tailscaled resyncs its
        # routing table on its own schedule and silently wipes out
        # manually-added routes - relying solely on the network-up dispatcher
        # event was observed to leave the fix un-applied for extended periods.
        systemd.services.tailscale-local-route-fix = {
          description = "Ensure home LAN route takes precedence over tailscale subnet route";
          serviceConfig.Type = "oneshot";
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

    homeManager = {
      home.stateVersion = "25.05";

      xdg.configFile."autostart/rog-control-center.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=ROG Control Center
        Exec=rog-control-center
        X-GNOME-Autostart-enabled=true
      '';

      dconf = {
        enable = true;
        settings = {
          "org/gnome/settings-daemon/plugins/media-keys".custom-keybindings = [
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/"
            "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom1/"
          ];
          "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0" = {
            binding = "Launch4";
            command = "asusctl profile -n";
            name = "Next fan profile";
          };
          "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom1" = {
            binding = "Launch1";
            command = "rog-control-center";
            name = "Open ROG control center";
          };
        };
      };
    };
  };
}
