{ config, lib, pkgs, armPkgs, ... }:

let
  cfg = config;
  epkgs = import ./packages.nix { inherit pkgs armPkgs; };
in
{
  config = lib.mkMerge [
    {
      system.binaries = [
        { src = "${armPkgs.unbound}/bin/unbound"; dst = "usr/sbin/unbound"; }
        { src = "${epkgs.miniChrony}/bin/chronyd"; dst = "usr/sbin/chronyd"; }
        { src = "${epkgs.miniChrony}/bin/chronyc"; dst = "usr/bin/chronyc"; }
        { src = "${armPkgs.dhcpcd}/sbin/dhcpcd"; dst = "usr/sbin/dhcpcd"; }
        { src = "${epkgs.miniWpaSupplicant}/sbin/wpa_supplicant"; dst = "usr/sbin/wpa_supplicant"; }
        { src = "${epkgs.miniWpaSupplicant}/sbin/wpa_cli"; dst = "usr/sbin/wpa_cli"; }
        { src = "${armPkgs.iptables-legacy}/bin/xtables-legacy-multi"; dst = "usr/sbin/xtables-legacy-multi"; }
        { src = "${armPkgs.e2fsprogs}/bin/chattr"; dst = "usr/bin/chattr"; }
        { src = "${armPkgs.e2fsprogs}/bin/lsattr"; dst = "usr/bin/lsattr"; }
      ];

      environment.etc = {
        "dhcpcd.conf".text = ''
          hostname
          clientid
          persistent
          option rapid_commit
          option domain_name_servers, domain_name, domain_search, host_name
          option classless_static_routes
          option interface_mtu
          require dhcp_server_identifier
          slaac private
          nohook resolv.conf
        '';

        "chrony.conf".text = ''
          ${lib.concatMapStrings (s: "server ${s} iburst\n") cfg.networking.ntp.servers}
          driftfile /var/lib/chrony/drift
          makestep 1.0 3
          rtcsync
        '';

        "unbound/unbound.conf".text = ''
          server:
          	interface: 127.0.0.1
          	port: 53
          	do-ip6: no
          	msg-cache-size: 2m
          	rrset-cache-size: 2m
          	username: "nobody"

          ${lib.concatMapStrings (h: "\tlocal-zone: \"${h}.\" always_nxdomain\n") cfg.networking.dns.sinkhole}
          forward-zone:
          	name: "."
          ${lib.concatMapStrings (f: "\tforward-addr: ${f}\n") cfg.networking.dns.forwarders}
        '';
      };

      s6.oneshots = {
        mount-fs = {
          up = ''
            mount -t proc proc /proc 2>/dev/null || true
            mount -t sysfs sysfs /sys 2>/dev/null || true
            mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
            mount -o remount,rw / 2>/dev/null || true
            mkdir -p /dev/pts /dev/shm /run /run/chrony /run/dhcpcd /tmp /var/log
            mount -t devpts devpts /dev/pts -o gid=5,mode=620 2>/dev/null || true
            mount -t tmpfs tmpfs /dev/shm -o mode=777 2>/dev/null || true
            mount -t tmpfs tmpfs /tmp 2>/dev/null || true
            hostname -F /etc/hostname
            ip link set lo up
            ip addr add 127.0.0.1/8 dev lo 2>/dev/null || true
            mdev -s 2>/dev/null || true
            echo 1488000 > /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq 2>/dev/null || true
            echo 96000 > /sys/devices/system/cpu/cpu0/cpufreq/scaling_min_freq 2>/dev/null || true
            echo interactive > /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || true
            echo 0 > /sys/class/freq_limit/limit 2>/dev/null || true
          '';
        };

        access-guard = {
          dependencies = [ "datamount" ];
          up = ''
            ${lib.concatMapStrings (cidr: ''
              ip route show ${cidr} | grep -q '^blackhole ' || ip route add blackhole ${cidr} || true
              iptables -C OUTPUT -d ${cidr} -j DROP 2>/dev/null || iptables -A OUTPUT -d ${cidr} -j DROP || true
            '') cfg.networking.dns.blackholeCidrs}

            for proto in udp tcp; do
              iptables -C OUTPUT -o lo -p "$proto" --dport 53 -j ACCEPT 2>/dev/null || iptables -A OUTPUT -o lo -p "$proto" --dport 53 -j ACCEPT || true
              ${lib.concatMapStrings (f: ''
                iptables -C OUTPUT -d ${f} -p "$proto" --dport 53 -j ACCEPT 2>/dev/null || iptables -A OUTPUT -d ${f} -p "$proto" --dport 53 -j ACCEPT || true
              '') cfg.networking.dns.forwarders}
              iptables -C OUTPUT -p "$proto" --dport 53 -j REJECT 2>/dev/null || iptables -A OUTPUT -p "$proto" --dport 53 -j REJECT || true
            done

            for p in /etc/unbound/unbound.conf /etc/hosts /root/.ssh/authorized_keys; do
              [ -f "$p" ] && chattr +i "$p" 2>/dev/null || true
            done
          '';
        };
      };

      s6.longruns = {
        syslogd = {
          dependencies = [ "mount-fs" ];
          run = ''exec /sbin/syslogd -n'';
        };

        unbound = {
          dependencies = [ "mount-fs" "access-guard" ];
          run = ''exec /usr/sbin/unbound -d -c /etc/unbound/unbound.conf'';
        };

        wpa-supplicant = {
          dependencies = [ "wifi-driver" ];
          run = ''exec /usr/sbin/wpa_supplicant -iwlan0 -Dnl80211 -c/vendor/wpa_supplicant.conf'';
        };

        dhcpcd = {
          dependencies = [ "wpa-supplicant" ];
          run = ''exec /usr/sbin/dhcpcd -B -c /bin/true -f /etc/dhcpcd.conf wlan0'';
        };

        chronyd = {
          dependencies = [ "unbound" "dhcpcd" ];
          run = ''exec /usr/sbin/chronyd -d -f /etc/chrony.conf'';
        };
      };

      s6.bundles.default.contents = [
        "mount-fs"
        "access-guard"
        "syslogd"
        "unbound"
        "wpa-supplicant"
        "dhcpcd"
        "chronyd"
      ];
    }

    (lib.mkIf cfg.services.dropbear.enable {
      system.binaries = [
        { src = "${armPkgs.dropbear}/bin/dropbear"; dst = "usr/sbin/dropbear"; }
        { src = "${armPkgs.dropbear}/bin/dropbearkey"; dst = "usr/bin/dropbearkey"; }
      ];

      s6.longruns.dropbear = {
        dependencies = [ "datamount" "access-guard" ];
        run = ''
          mkdir -p /data/ssh
          [ -f /data/ssh/host_ed25519 ] || /usr/bin/dropbearkey -t ed25519 -f /data/ssh/host_ed25519
          exec /usr/sbin/dropbear -F -E -s -p 22 -r /data/ssh/host_ed25519
        '';
      };

      s6.bundles.default.contents = [ "dropbear" ];
    })

    (lib.mkIf cfg.services.tailscale.enable {
      system.binaries = [
        { src = "${epkgs.miniTailscale}/bin/tailscaled"; dst = "usr/sbin/tailscaled"; }
      ];

      system.extraRootfsCommands = ''
        ln -sf ../sbin/tailscaled "$ROOT/usr/bin/tailscale"
      '';

      s6.longruns.tailscaled = {
        dependencies = [ "datamount" "unbound" "dhcpcd" ];
        run = ''
          mkdir -p /run/tailscale /data/tailscale
          chmod 700 /data/tailscale
          exec /usr/sbin/tailscaled \
            --state=/data/tailscale/tailscaled.state \
            --socket=/run/tailscale/tailscaled.sock \
            --tun=tailscale0 \
            --port=41641
        '';
      };

      s6.bundles.default.contents = [ "tailscaled" ];
    })

    (lib.mkIf cfg.services.spotify.enable {
      system.binaries = [
        { src = "${epkgs.miniLibrespot}/bin/.librespot-wrapped"; dst = "usr/bin/librespot"; }
      ];

      s6.longruns.librespot = {
        dependencies = [ "datamount" "unbound" "dhcpcd" "chronyd" ] ++ lib.optional cfg.services.quasar.enable "linkplay";
        run = ''
          mkdir -p /data/spotify
          export LD_LIBRARY_PATH=/lib:/usr/lib:/system/vendor/quasar/libs
          export ALSA_CONFIG_PATH=/system/workdir/lib/alsa/alsa.conf
          export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
          exec /usr/bin/librespot \
            --name "Yandex Mini" \
            --device-type speaker \
            --backend alsa \
            --device plug:dmixer \
            --bitrate 320 \
            --initial-volume 50 \
            --cache /data/spotify \
            --disable-audio-cache \
            --zeroconf-port 24879
        '';
      };

      s6.bundles.default.contents = [ "librespot" ];
    })
  ];
}
