{ cfg, lib, pkgs }:

let
  stockFirmware = pkgs.stdenvNoCC.mkDerivation {
    name = "yandexmini-1.369-update.zip";
    outputHashMode = "flat";
    outputHashAlgo = "sha256";
    outputHash = "dab90d70a8e814539060100a25c44c48c2e45e36b032015bfa1188607d49d5d1";
    preferLocalBuild = true;
    allowSubstitutes = false;
    builder = pkgs.writeScript "require-yandexmini-firmware" ''
      #!${pkgs.runtimeShell}
      cat >&2 <<'EOF'
      Missing yandexmini-1.369-update.zip in /nix/store.
      Add it with:
        nix-store --add-fixed sha256 yandexmini-1.369-update.zip
      EOF
      exit 1
    '';
  };
in
pkgs.runCommand "whismur-vendor-quasar"
{
  nativeBuildInputs = with pkgs; [
    cpio
    gnutar
    jq
    patchelf
    python3
    ubi_reader
  ];
} ''
    mkdir -p work/tar work/swu work/stock
    tar -xf ${stockFirmware} -C work/tar
    (cd work/swu && cpio -id < ../tar/yandex_io_ota_enc.swu)
    ubireader_extract_files -o work/stock work/swu/rootfs.ubifs || true

    STOCK=$PWD/work/stock
    mkdir -p \
      "$out/bin" "$out/lib" "$out/usr/lib" "$out/etc/init.d" "$out/usr/bin" \
      "$out/system/vendor" "$out/system"

    cp -a "$STOCK/bin/fw_printenv" "$out/bin/"
    cp -a "$STOCK/lib/modules" "$out/lib/"
    cp -a "$STOCK/usr/lib/libusb-1.0.so"* "$out/usr/lib/"
    cp -a "$STOCK/usr/lib/libssl.so.1.0.0" "$out/usr/lib/"
    cp -a "$STOCK/etc/wifi" "$out/etc/"
    cp -a "$STOCK/etc/bluetooth" "$out/etc/"
    cp -a "$STOCK/etc/asound.conf" "$out/etc/"
    cp -a "$STOCK/etc/fw_env.config" "$out/etc/"
    cp -a "$STOCK/etc/wpa_supplicant.conf" "$out/etc/" 2>/dev/null || true
    cp -a "$STOCK/etc/init.d/S89usbgadget" "$out/etc/init.d/"
    cp -a "$STOCK/usr/bin/multi_wifi_load_driver" "$out/usr/bin/"
    cp -a "$STOCK/usr/bin/adbd_backup" "$out/usr/bin/adbd"

    python3 -c '
  data = bytearray(open("'"$STOCK"'/usr/bin/adbd_backup", "rb").read())
  assert data[7348] == 0xad and data[79721:79724] == b"adb"
  data[7348] = 0xae
  data[79721:79724] = b"net"
  open("'"$out"'/usr/bin/adbd-net", "wb").write(data)
  '
    chmod 0755 "$out/usr/bin/adbd-net"

    cp -a "$STOCK/system/vendor/quasar" "$out/system/vendor/"
    cp -a "$STOCK/system/workdir" "$out/system/"
    rm -rf \
      "$out/system/vendor/quasar/sounds/ar-SA" \
      "$out/system/vendor/quasar/factory_test" \
      "$out/system/workdir/bin/bt_demo" \
      "$out/system/workdir/jffs2.img"

    chmod 0755 \
      "$out/bin/fw_printenv" \
      "$out/usr/bin/multi_wifi_load_driver" \
      "$out/usr/bin/adbd" \
      "$out/etc/init.d/S89usbgadget" \
      "$out/system/vendor/quasar/maind" \
      "$out/system/vendor/quasar/quasar_launcher2" \
      "$out/system/vendor/quasar/openssl" \
      "$out/system/vendor/quasar/q" \
      "$out/system/vendor/quasar/"*.sh \
      "$out/system/workdir/bin/"* \
      "$out/system/workdir/script/"* 2>/dev/null || true

    for vb in \
      "$out/bin/fw_printenv" \
      "$out/usr/bin/multi_wifi_load_driver" \
      "$out/usr/bin/adbd" \
      "$out/usr/bin/adbd-net" \
      "$out/system/vendor/quasar/"* \
      "$out/system/workdir/bin/"*; do
      [ -f "$vb" ] && [ ! -L "$vb" ] && patchelf --force-rpath --set-rpath /system/vendor/quasar/libs:/system/workdir/lib:/lib:/usr/lib "$vb" 2>/dev/null || true
    done

    rm -f \
      "$out/system/workdir/script/local_upgrade.sh" \
      "$out/system/workdir/script/check_a01remoteupdate.sh" \
      "$out/system/workdir/script/run_a01remoteupdate.sh" \
      "$out/system/workdir/script/burnrootImage.sh"

    jq --argjson blockOta ${lib.boolToString cfg.services.quasar.blockOta} \
       --argjson disableTelemetry ${lib.boolToString cfg.services.quasar.disableTelemetry} '
      .nodes |= map(
        .tasks |= map(
          select(
            ((.name != "updatesd") or ($blockOta | not))
            and (((.name != "telemetry") and (.name != "fluent-bitd")) or ($disableTelemetry | not))
          )
        )
      )
    ' "$STOCK/system/vendor/quasar/launch.json" > "$out/system/vendor/quasar/launch.json"

    jq --argjson maxWifi ${toString cfg.services.quasar.maxStoredWifiNetworks} \
       --argjson blockOta ${lib.boolToString cfg.services.quasar.blockOta} \
       --argjson disableTelemetry ${lib.boolToString cfg.services.quasar.disableTelemetry} '
      (if $disableTelemetry then
        walk(
          if type == "object" and has("Minidump") and (.Minidump | type == "object") then
            .Minidump.enabled = false | .Minidump.moveToMetrica = false
          else
            .
          end
        )
        | .teleme3d.appmetrica.mode = "white"
        | .teleme3d.appmetrica.events = {}
        | .teleme3d.clickdaemon.events = {}
        | .teleme3d.persistentAppmetrica.events = {}
        | .teleme3d.persistentBatcher.enabled = false
        | .telemetry.enableTeleme3d = false
        | .aliced.voiceDialogSettings.spotterLoggingRareEventPercent = 0
      else . end)
      | (if $blockOta then
        .updatesd.updateAllowedAtStartForAll = false
        | .updatesd.updateAllowedAtStartForCritical = false
        | .updatesd.applyUpdateScript = "/usr/local/bin/refuse-update"
      else . end)
      | .adbd.quasmodromDeactivateCmd = "/bin/true"
      | .adbd.allDeactivateCmd = "/bin/true"
      | .wifid.maxStoredWifiNetworks = $maxWifi
    ' "$STOCK/system/vendor/quasar/quasar.cfg" > "$out/system/vendor/quasar/quasar.cfg"

    ${lib.optionalString cfg.services.quasar.blockOta ''
      mkdir -p "$out/usr/local/bin"
      cat > "$out/usr/local/bin/refuse-update" <<'EOF'
  #!/bin/sh
  echo 'OTA blocked' >&2
  exit 1
  EOF
      chmod 0755 "$out/usr/local/bin/refuse-update"
      for target in \
        "$out/system/vendor/quasar/device_ota_update.sh" \
        "$out/system/vendor/quasar/a01localupdate" \
        "$out/system/workdir/bin/a01localupdate" \
        "$out/usr/bin/apply_packed_ota" \
        "$out/usr/bin/nand_updater" \
        "$out/usr/bin/swupdate"; do
        rm -f "$target"
        cp "$out/usr/local/bin/refuse-update" "$target"
        chmod 0755 "$target"
      done
    ''}
''
