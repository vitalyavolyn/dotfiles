{ inputs, ... }:

{
  den.aspects.dnstt.nixos = { config, lib, pkgs, ... }:
    let
      cfg = config.services.dnstt;
      stateDir = "/var/lib/dnstt";
      package = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.dnstt;
    in
    {
      options.services.dnstt = {
        domain = lib.mkOption {
          type = lib.types.str;
          description = "DNS zone delegated to this host with an NS record";
          example = "t.example.com";
        };

        upstream = lib.mkOption {
          type = lib.types.str;
          default = "127.0.0.1:22";
          description = "TCP address that tunnel streams are forwarded to";
        };
      };

      config = {
        networking.firewall.allowedUDPPorts = [ 53 ];

        systemd.services.dnstt = {
          description = "DNS tunnel server";
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          wantedBy = [ "multi-user.target" ];
          path = [ package pkgs.iproute2 pkgs.gawk ];
          enableStrictShellChecks = true;
          script = ''
            if [ ! -s ${stateDir}/server.key ]; then
              dnstt-server -gen-key -privkey-file ${stateDir}/server.key -pubkey-file ${stateDir}/server.pub
            fi

            address="$(ip -4 -o route get 1.1.1.1 | awk '{ for (i = 1; i < NF; i++) if ($i == "src") print $(i + 1) }')"
            exec dnstt-server -udp "$address:53" -privkey-file ${stateDir}/server.key ${cfg.domain} ${cfg.upstream}
          '';

          serviceConfig = {
            DynamicUser = true;
            StateDirectory = "dnstt";
            StateDirectoryMode = "0700";
            AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
            CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];
            Restart = "always";
            RestartSec = 5;
          };
        };
      };
    };
}
