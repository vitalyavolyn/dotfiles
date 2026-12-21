{ config, lib, pkgs, armPkgs, ... }:

let
  cfg = config;
  manifest = pkgs.writeText "whismur-binaries.json" (builtins.toJSON cfg.system.binaries);

  initScript = pkgs.writeScript "whismur-init" ''
    #!/bin/sh
    export PATH=/usr/sbin:/usr/bin:/sbin:/bin
    mount -t proc proc /proc 2>/dev/null || true
    mount -t sysfs sysfs /sys 2>/dev/null || true
    mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
    mount -t tmpfs tmpfs /run -o mode=755 2>/dev/null || true
    mkdir -p /run/service

    (
      sleep 1
      if ! (s6-rc-init -c /etc/s6-rc/compiled /run/service && s6-rc -u change default); then
        mkdir -p /dev/pts
        mount -t devpts devpts /dev/pts 2>/dev/null || true
        /etc/init.d/S89usbgadget start 2>/dev/null || true
        /usr/bin/adbd-net &
      fi
    ) >/dev/console 2>&1 &

    exec /bin/s6-svscan /run/service
  '';

  authorizedKeysFile = pkgs.writeText "authorized_keys" (
    lib.concatStringsSep "\n" cfg.users.users.root.openssh.authorizedKeys.keys + "\n"
  );

  assembleRootfs = pkgs.writeShellScript "assemble-whismur-rootfs" ''
    set -euo pipefail
    ROOT=$1
    OUT=$2

    mkdir -p \
      "$ROOT/bin" "$ROOT/sbin" "$ROOT/lib" \
      "$ROOT/usr/bin" "$ROOT/usr/sbin" "$ROOT/usr/lib" \
      "$ROOT/etc/ssl/certs" "$ROOT/etc/s6-rc" "$ROOT/etc/init.d" \
      "$ROOT/proc" "$ROOT/sys" "$ROOT/dev" "$ROOT/run" "$ROOT/tmp" \
      "$ROOT/var/log" "$ROOT/var/lib" \
      "$ROOT/root/.ssh" "$ROOT/bkupgrade"
    ln -sfn /run "$ROOT/var/run"
    ln -sfn /run "$ROOT/var/lock"
    ln -sfn /run/chrony "$ROOT/var/lib/chrony"
    ln -sfn /run/dhcpcd "$ROOT/var/lib/dhcpcd"

    cp -a ${armPkgs.glibc}/lib/ld-*.so* "$ROOT/lib/"
    for f in libnss_files.so.2 libnss_dns.so.2 libresolv.so.2 libdl.so.2 librt.so.1 libpthread.so.0 libm.so.6; do
      cp -L ${armPkgs.glibc}/lib/$f "$ROOT/lib/$f"
    done
    for f in libstdc++.so.6 libgcc_s.so.1; do
      cp -L ${armPkgs.stdenv.cc.cc.lib}/lib/$f "$ROOT/lib/$f"
    done
    cp -L ${armPkgs.libxcrypt-legacy}/lib/libcrypt.so.1 "$ROOT/lib/libcrypt.so.1"
    ln -sf lib "$ROOT/lib32"

    for link in ${armPkgs.busybox}/bin/*; do
      name=$(basename "$link")
      [ "$name" = "busybox" ] && continue
      ln -sf busybox "$ROOT/bin/$name"
    done
    for s in mdev reboot poweroff syslogd start-stop-daemon; do
      ln -sf ../bin/busybox "$ROOT/sbin/$s"
    done

    python3 ${./collect-elfs.py} \
      "$ROOT" \
      ${armPkgs.stdenv.cc.bintools.bintools}/bin/armv7l-unknown-linux-gnueabihf-strip \
      ${manifest}

    ln -sf xtables-legacy-multi "$ROOT/usr/sbin/iptables"
    ln -sf xtables-legacy-multi "$ROOT/usr/sbin/iptables-restore"
    ln -sf xtables-legacy-multi "$ROOT/usr/sbin/iptables-save"

    cp -L ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt "$ROOT/etc/ssl/certs/ca-certificates.crt"

    cp -a ${cfg.system.build.s6RcCompiled} "$ROOT/etc/s6-rc/compiled"
    chmod -R u+w "$ROOT/etc/s6-rc/compiled"
    for f in "$ROOT/etc/s6-rc/compiled/servicedirs/"*/run; do
      [ -f "$f" ] && sed -i -E 's#/nix/store/[^/]+/(bin|libexec)/#/bin/#g' "$f"
    done
    for p in ${armPkgs.s6} ${armPkgs.s6-rc} ${lib.getBin armPkgs.s6-rc} ${armPkgs.s6-rc.lib} ${lib.getBin armPkgs.execline}; do
      mkdir -p "$ROOT$p"
      ln -sfn /bin "$ROOT$p/bin"
      ln -sfn /bin "$ROOT$p/libexec"
    done
    cp -a ${cfg.system.build.s6RcScripts} "$ROOT/etc/s6-rc/scripts"
    cp ${initScript} "$ROOT/sbin/init"
    chmod 0755 "$ROOT/sbin/init"
    ln -sf sbin/init "$ROOT/init"

    ${lib.concatMapStringsSep "\n" (tree: ''
      cp -a ${tree}/. "$ROOT/"
    '') cfg.system.vendorTrees}
    chmod -R u+w "$ROOT"

    ${cfg.system.extraRootfsCommands}

    ${lib.concatStringsSep "\n" (lib.mapAttrsToList (path: file: ''
      mkdir -p "$ROOT/etc/$(dirname "${path}")"
      cp ${pkgs.writeText (baseNameOf path) file.text} "$ROOT/etc/${path}"
      chmod ${file.mode} "$ROOT/etc/${path}"
    '') cfg.environment.etc)}

    cp ${authorizedKeysFile} "$ROOT/root/.ssh/authorized_keys"
    chmod 0700 "$ROOT/root/.ssh"
    chmod 0600 "$ROOT/root/.ssh/authorized_keys"

    python3 ${./collect-elfs.py} --verify "$ROOT" ${lib.escapeShellArgs cfg.system.extraLibDirs}

    chown -R 0:0 "$ROOT"

    mkfs.ubifs -r "$ROOT" \
      -m ${toString cfg.system.ubifs.minIoSize} \
      -e ${toString cfg.system.ubifs.lebSize} \
      -c ${toString cfg.system.ubifs.maxLebCnt} \
      -x zlib \
      -o "$OUT/images/rootfs.ubifs"
    tar -cf "$OUT/images/rootfs.tar" -C "$ROOT" .
  '';

  image = pkgs.runCommand "${cfg.networking.hostName}-rom"
    {
      nativeBuildInputs = with pkgs; [
        fakeroot
        gnutar
        mtdutils
        patchelf
        python3
      ];
    } ''
    mkdir -p work/rootfs $out/images
    fakeroot -- ${assembleRootfs} "$PWD/work/rootfs" "$out"
  '';
in
{
  system.build.image = image;
}
