{ inputs, ... }:

let
  mkApp = import ./_mk-app.nix;
  inherit (inputs.self.lib) homelab;
in
{
  den.aspects.proxy-clients = mkApp {
    darwinCasks = [ "happ" ];
    nixosHomePackages = pkgs: [ pkgs.v2rayn ];

    home = { lib, pkgs, ... }:
      let
        dnstt = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.dnstt;
        defaultGateway =
          if pkgs.stdenv.hostPlatform.isDarwin
          then "/sbin/route -n get default | awk '/gateway:/ { print $2 }'"
          else "ip -4 route show default | awk '{ print $3; exit }'";
        lanAddress =
          if pkgs.stdenv.hostPlatform.isDarwin
          then "/usr/sbin/ipconfig getifaddr \"$(/sbin/route -n get default | awk '/interface:/ { print $2 }')\""
          else "ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == \"src\") { print $(i + 1); exit } }'";
        dns-tunnel = pkgs.writeShellApplication {
          name = "dns-tunnel";
          runtimeInputs = [ dnstt pkgs.gawk ]
            ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.iproute2;
          text = ''
            if [ "$#" -gt 0 ]; then
              resolvers=("$@")
            else
              resolvers=(8.8.8.8 "$(${defaultGateway} || true)")
            fi

            if (exec 3<>/dev/tcp/127.0.0.1/1080) 2>/dev/null; then
              echo "Port 1080 is already in use. Is dns-tunnel already running?" >&2
              exit 1
            fi

            lan="$(${lanAddress} || true)"
            lan="''${lan:-127.0.0.1}"

            pids=()
            stop() {
              if [ "''${#pids[@]}" -gt 0 ]; then
                kill "''${pids[@]}" 2>/dev/null || true
                wait "''${pids[@]}" 2>/dev/null || true
                pids=()
              fi
            }
            trap stop EXIT
            trap 'exit 0' INT TERM HUP

            while true; do
              for resolver in "''${resolvers[@]}"; do
                [ -n "$resolver" ] || continue
                echo "Trying DNS server $resolver..."
                dnstt-client -udp "$resolver:53" \
                  -pubkey 5eee78158343cee99e90713350d8eb158259d8f828523d2340fe607a62b19b7a \
                  t.${homelab.domain} 127.0.0.1:17053 >/dev/null 2>&1 &
                pids=("$!")
                sleep 1
                ssh -N -D 0.0.0.0:1080 -p 17053 \
                  -o HostKeyAlias=porygon \
                  -o ConnectTimeout=20 \
                  -o ExitOnForwardFailure=yes \
                  -o ServerAliveInterval=15 \
                  -o PermitLocalCommand=yes \
                  -o LocalCommand="echo 'Connected. SOCKS5 proxy: 127.0.0.1:1080 here, $lan:1080 on LAN" \
                  vitalya@127.0.0.1 &
                pids+=("$!")
                wait "$!" || true
                stop
              done
              sleep 2
            done
          '';
        };
      in
      {
        home.packages = [ pkgs.xray dnstt dns-tunnel ];
      };
  };
}
