{ config, lib, pkgs, armPkgs, ... }:

let
  cfg = config;
  vendorQuasar = import ./vendor-quasar.nix { inherit cfg lib pkgs; };
in
{
  config = lib.mkMerge [
    {
      system.ubifs = {
        minIoSize = 2048;
        lebSize = 126976;
        maxLebCnt = 596;
      };

      system.vendorTrees = [ vendorQuasar ];

      system.extraLibDirs = [
        "system/vendor/quasar/libs"
        "system/workdir/lib"
      ];

      system.extraRootfsCommands = ''
        ln -sfn /bkupgrade/data "$ROOT/data"
        ln -sfn /bkupgrade "$ROOT/vendor"
        ln -sfn /system/vendor/quasar/libs/libasound.so.2 "$ROOT/lib/libasound.so.2"
        mkdir -p "$ROOT${armPkgs.alsa-lib}/share"
        ln -sfn /system/workdir/lib/alsa "$ROOT${armPkgs.alsa-lib}/share/alsa"
      '';

      system.binaries = [
        { src = "${armPkgs.mtdutils}/bin/ubiattach"; dst = "usr/sbin/ubiattach"; }
        { src = "${armPkgs.mtdutils}/bin/ubinfo"; dst = "usr/sbin/ubinfo"; }
        { src = "${armPkgs.mtdutils}/bin/ubiupdatevol"; dst = "usr/sbin/ubiupdatevol"; }
      ];

      s6.oneshots = {
        datamount = {
          dependencies = [ "mount-fs" ];
          up = ''
            mkdir -p /bkupgrade
            mtd_num=$(awk -F: '/"bkupgrade"/ { gsub("mtd", "", $1); print $1 }' /proc/mtd)
            [ -n "$mtd_num" ] || exit 1
            ubiattach /dev/ubi_ctrl -m "$mtd_num" 2>/dev/null || true
            for vol in /sys/class/ubi/ubi*_*/name; do
              [ -r "$vol" ] || continue
              if [ "$(cat "$vol")" = "bkupgrade" ]; then
                dev=$(basename "$(dirname "$vol")")
                mount -t ubifs "/dev/$dev" /bkupgrade
                mkdir -p /bkupgrade/data
                exit 0
              fi
            done
            echo "datamount: bkupgrade UBI volume not found (refusing to format)" >&2
            exit 1
          '';
        };

        ota-guard = {
          dependencies = [ "datamount" ];
          up = lib.optionalString cfg.services.quasar.blockOta ''
            for p in \
              /system/vendor/quasar/device_ota_update.sh \
              /system/vendor/quasar/a01localupdate \
              /system/workdir/bin/a01localupdate \
              /usr/bin/apply_packed_ota \
              /usr/bin/nand_updater \
              /usr/bin/swupdate \
              /system/vendor/quasar/launch.json \
              /system/vendor/quasar/quasar.cfg \
              /usr/local/bin/refuse-update
            do
              [ -f "$p" ] && chattr +i "$p" 2>/dev/null || true
            done
          '';
        };

        wifi-driver = {
          dependencies = [ "datamount" ];
          up = ''
            /usr/bin/multi_wifi_load_driver station 1
            [ -f /vendor/wpa_supplicant.conf ] || cp /etc/wpa_supplicant.conf /vendor/wpa_supplicant.conf 2>/dev/null || true
          '';
        };

        usb-gadget = {
          dependencies = [ "datamount" ];
          up = ''
            [ -x /etc/init.d/S89usbgadget ] && /etc/init.d/S89usbgadget start || true
          '';
        };
      };

      s6.bundles.default.contents = [
        "datamount"
        "ota-guard"
        "wifi-driver"
        "usb-gadget"
      ];
    }

    (lib.mkIf cfg.services.adbdNet.enable {
      s6.longruns.adbd-net = {
        dependencies = [ "datamount" "access-guard" ];
        run = ''
          mkdir -p /data/quasar
          [ -e /data/quasar/activate_adb_glagol ] || touch /data/quasar/activate_adb_glagol
          chattr +i /data/quasar/activate_adb_glagol 2>/dev/null || true
          exec /usr/bin/adbd-net
        '';
      };

      s6.bundles.default.contents = [ "adbd-net" ];
    })

    (lib.mkIf cfg.services.quasar.disableTelemetry {
      networking.dns = {
        sinkhole = [
          "clck.yandex.net"
          "startup.mobile.yandex.net"
          "report.appmetrica.yandex.net"
          "clck.yasmina.yango.com"
          "startup.appmetrica.yango.com"
          "log.strm.yandex.ru"
          "ntp.yantp.net"
        ];
        blackholeCidrs = [ "77.88.8.0/24" ];
      };
    })

    (lib.mkIf cfg.services.quasar.enable {
      s6.longruns = {
        linkplay = {
          dependencies = [ "datamount" ];
          run = ''
            [ -c /dev/nvram ] || mknod /dev/nvram c 211 0
            cp /system/workdir/lib/alsa/dmixer_48k.conf /system/workdir/lib/alsa/dmixer.conf 2>/dev/null || true
            mkdir -p /tmp/web /vendor/bsa
            ln -sfn /dev/i2c-4 /dev/i2cM0
            cd /system/workdir
            . /system/workdir/evn_amlogic.sh
            export LD_LIBRARY_PATH="''${LD_LIBRARY_PATH:+''${LD_LIBRARY_PATH}:}/lib:/usr/lib:/system/vendor/quasar/libs:/system/workdir/lib"
            . /system/workdir/user/evn_user.sh
            exec /system/workdir/bin/rootApp
          '';
        };

        quasar = {
          dependencies = [ "linkplay" "unbound" "ota-guard" ];
          run = ''
            echo 1 > /proc/sys/vm/overcommit_memory
            mkdir -p /data/quasar/logs /data/quasar/data /lib/linkplay_a98 /usr/share
            chmod 777 /data/quasar /data/quasar/logs
            ln -sfn /system/vendor/quasar/libs /lib/linkplay_a98/alsa-lib
            ln -sfn /system/workdir/lib/alsa /usr/share/alsa
            [ -p /tmp/loop_capture_pcm ] || mkfifo /tmp/loop_capture_pcm
            rm -f /data/quasar/_*
            export LD_LIBRARY_PATH="/system/vendor/quasar:/system/vendor/quasar/libs:/system/workdir/lib:/lib:/usr/lib"
            export GST_PLUGIN_PATH="/system/vendor/quasar/libs"
            export ALSA_CONFIG_PATH="/system/workdir/lib/alsa/alsa.conf"
            export CA_CERTIFICATES="/system/vendor/quasar/ca-certificates.crt"
            export PATH="/system/vendor/quasar:$PATH"
            ulimit -n 10240
            ulimit -s 1024
            (sleep 10; hostname -F /etc/hostname) &
            cd /data/quasar
            exec /system/vendor/quasar/quasar_launcher2 /system/vendor/quasar/launch.json
          '';
        };
      };

      s6.bundles.default.contents = [ "linkplay" "quasar" ];
    })
  ];
}
