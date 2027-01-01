{ inputs, ... }:

{
  den.aspects.xray.nixos = { config, lib, pkgs, ... }:
    let
      inherit (inputs.self.lib) homelab;
      cfg = config.services.xray;
      stateDir = "/etc/xray";
      port = 8444;

      settings = {
        log = { access = "none"; loglevel = "warning"; };
        inbounds = [{
          listen = "127.0.0.1";
          inherit port;
          protocol = "vless";
          settings = {
            clients = [{ id = "@uuid@"; }];
            decryption = "@decryption@";
          };
          streamSettings = {
            network = "xhttp";
            xhttpSettings = { path = "/@path@"; mode = "auto"; };
          };
          sniffing = {
            enabled = true;
            destOverride = [ "http" "tls" "quic" ];
          };
        }];
        outbounds = [
          { tag = "direct"; protocol = "freedom"; streamSettings.sockopt.domainStrategy = "UseIPv4"; }
          { tag = "block"; protocol = "blackhole"; }
        ];
        # Keep proxy clients out of loopback, the tailnet, podman and OCI metadata.
        routing = {
          domainStrategy = "IPOnDemand";
          rules = [{
            outboundTag = "block";
            ip = [
              "0.0.0.0/8"
              "10.0.0.0/8"
              "100.64.0.0/10"
              "127.0.0.0/8"
              "169.254.0.0/16"
              "172.16.0.0/12"
              "192.168.0.0/16"
              "::/127"
              "fc00::/7"
              "fe80::/10"
            ];
          }];
        };
      };

      catchAlls = {
        tcp = config.networking.firewall.allowedTCPPorts;
      } // lib.optionalAttrs (cfg.quicPorts != [ ]) {
        udp = [ 68 ] ++ config.networking.firewall.allowedUDPPorts;
      };
      catchAllJump = proto:
        "PREROUTING -i ${cfg.catchAllInterface} -p ${proto} -m addrtype --dst-type LOCAL -j xray-catch-all-${proto}";
      removeCatchAll = lib.concatMapStrings
        (proto: ''
          iptables -w -t nat -D ${catchAllJump proto} 2>/dev/null || true
          iptables -w -t nat -F xray-catch-all-${proto} 2>/dev/null || true
          iptables -w -t nat -X xray-catch-all-${proto} 2>/dev/null || true
        '') [ "tcp" "udp" ];
      addCatchAll = lib.concatStrings (lib.mapAttrsToList
        (proto: usedPorts: ''
          iptables -w -t nat -N xray-catch-all-${proto}
          ${lib.concatMapStrings (p: ''
            iptables -w -t nat -A xray-catch-all-${proto} -p ${proto} --dport ${toString p} -j RETURN
          '') usedPorts}
          iptables -w -t nat -A xray-catch-all-${proto} -p ${proto} -j REDIRECT --to-ports 443
          iptables -w -t nat -A ${catchAllJump proto}
        '')
        catchAlls);

      template = pkgs.writeText "xray-template.json" (builtins.toJSON settings);
      locationTemplate = pkgs.writeText "xray-nginx-location.conf" ''
        location /@path@ {
          access_log off;
          client_max_body_size 0;
          client_body_timeout 5m;
          grpc_read_timeout 5m;
          grpc_send_timeout 5m;
          grpc_set_header Host $host;
          grpc_pass grpc://127.0.0.1:${toString port};
        }
      '';
    in
    {
      options.services.xray = {
        directHost = lib.mkOption {
          type = lib.types.str;
          description = "Existing public nginx virtual host";
        };

        extraPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [ ];
          description = "Additional TCP ports serving the direct host, for networks that filter 443";
        };

        quicPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [ ];
          description = "UDP ports serving the direct host over HTTP/3";
        };

        catchAllInterface = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Public interface whose unused TCP ports, and UDP ports if quicPorts is set, are redirected to port 443";
          example = "eth0";
        };

        cdnHost = lib.mkOption {
          type = lib.types.str;
          description = "Virtual host reached through Cloudflare's proxy";
        };
      };

      config = {
        services.xray = {
          enable = true;
          settingsFile = "${stateDir}/config.json";
        };

        systemd.services.xray-init = {
          description = "Generate Xray secrets if missing and render its config";
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          path = [ cfg.package pkgs.openssl pkgs.dig ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          enableStrictShellChecks = true;
          script = ''
            umask 077
            dir=${stateDir}
            install -d -m 0711 "$dir"
            install -d -m 0750 -g nginx "$dir/nginx"

            if [ ! -s "$dir/encryption" ]; then
              pair="$(xray vlessenc)"
              field() { printf '%s\n' "$pair" | sed -nE "s/.*\"$1\": *\"([^\"]+)\".*/\1/p" | head -n 1; }
              xray uuid > "$dir/uuid"
              openssl rand -hex 16 > "$dir/path"
              field decryption > "$dir/decryption"
              field encryption > "$dir/encryption"
            fi

            uuid="$(cat "$dir/uuid")"
            path="$(cat "$dir/path")"
            decryption="$(cat "$dir/decryption")"
            encryption="$(cat "$dir/encryption")"
            [ -n "$uuid" ] && [ -n "$path" ] && [ -n "$decryption" ] && [ -n "$encryption" ]

            render() { sed -e "s|@uuid@|$uuid|g" -e "s|@path@|$path|g" -e "s|@decryption@|$decryption|g" "$1"; }
            render ${template} > "$dir/config.json"
            render ${locationTemplate} > "$dir/nginx/location.conf"
            chgrp nginx "$dir/nginx/location.conf"
            chmod 0640 "$dir/nginx/location.conf"

            ip="$(dig +short +time=2 +tries=2 A ${cfg.directHost} @1.1.1.1 | grep -Em1 '^[0-9.]+$' || true)"
            if [ -n "$ip" ]; then
              echo "$ip" > "$dir/ip"
            elif [ -s "$dir/ip" ]; then
              ip="$(cat "$dir/ip")"
            fi

            link() { echo "vless://$uuid@$1:$2?encryption=$encryption&security=tls&sni=$3&fp=chrome&alpn=$6&type=xhttp&host=$3&path=%2F$path&mode=$4#$5"; }
            {
              link ${cfg.directHost} 443 ${cfg.directHost} auto porygon-direct h2
              link ${cfg.cdnHost} 443 ${cfg.cdnHost} packet-up porygon-cloudflare h2
              if [ -n "$ip" ]; then
                for port in ${toString ([ 443 ] ++ cfg.extraPorts)}; do
                  link "$ip" "$port" ${cfg.directHost} auto "porygon-ip-$port" h2
                done
                ${lib.concatMapStrings (p: ''
                  link "$ip" ${toString p} ${cfg.directHost} auto porygon-quic-${toString p} h3
                '') cfg.quicPorts}
              fi
            } > "$dir/client-links.txt"
          '';
        };

        systemd.services.xray = {
          requires = [ "xray-init.service" ];
          after = [ "xray-init.service" "network-online.target" ];
          wants = [ "network-online.target" ];
          serviceConfig.Restart = "on-failure";
        };

        systemd.services.nginx = {
          wants = [ "xray-init.service" ];
          after = [ "xray-init.service" ];
        };

        networking.firewall = {
          allowedTCPPorts = cfg.extraPorts;
          allowedUDPPorts = cfg.quicPorts;
          extraCommands = lib.mkIf (cfg.catchAllInterface != null) (removeCatchAll + addCatchAll);
          extraStopCommands = lib.mkIf (cfg.catchAllInterface != null) removeCatchAll;
        };

        # The wildcard include matches nothing rather than breaking nginx if xray-init fails.
        services.nginx.virtualHosts = {
          ${cfg.directHost}.extraConfig = ''
            ${lib.concatMapStrings (p: ''
              listen 0.0.0.0:${toString p} ssl;
              listen [::]:${toString p} ssl;
            '') cfg.extraPorts}
            ${lib.concatMapStrings (p: ''
              listen 0.0.0.0:${toString p} quic;
              listen [::]:${toString p} quic;
            '') cfg.quicPorts}
            include ${stateDir}/nginx/*.conf;
          '';
          ${cfg.cdnHost} = {
            useACMEHost = homelab.domain;
            forceSSL = true;
            locations."/".return = "404";
            extraConfig = "include ${stateDir}/nginx/*.conf;";
          };
        };
      };
    };
}
