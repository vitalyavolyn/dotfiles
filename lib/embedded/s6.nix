{ config, lib, pkgs, armPkgs, ... }:

let
  cfg = config;
  hostName = cfg.networking.hostName;
  epkgs = import ./packages.nix { inherit pkgs armPkgs; };

  s6RcSource = pkgs.runCommand "${hostName}-s6-rc-src" { } ''
        mkdir -p $out

        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: svc: ''
          mkdir -p "$out/${name}" "$out/${name}/dependencies.d"
          echo oneshot > "$out/${name}/type"
          echo "/bin/sh /etc/s6-rc/scripts/${name}-up" > "$out/${name}/up"
          ${lib.optionalString (svc.down != null) ''
          echo "/bin/sh /etc/s6-rc/scripts/${name}-down" > "$out/${name}/down"
          ''}
          ${lib.concatMapStringsSep "\n" (dep: ''touch "$out/${name}/dependencies.d/${dep}"'') svc.dependencies}
        '') cfg.s6.oneshots)}

        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: svc: ''
          mkdir -p "$out/${name}" "$out/${name}/dependencies.d"
          echo longrun > "$out/${name}/type"
          cat > "$out/${name}/run" <<'S6EOF'
    #!/bin/sh
    exec 2>&1
    ${svc.run}
    S6EOF
          chmod 0755 "$out/${name}/run"
          ${lib.concatMapStringsSep "\n" (dep: ''touch "$out/${name}/dependencies.d/${dep}"'') svc.dependencies}
        '') cfg.s6.longruns)}

        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: bundle: ''
          mkdir -p "$out/${name}/contents.d"
          echo bundle > "$out/${name}/type"
          ${lib.concatMapStringsSep "\n" (item: ''touch "$out/${name}/contents.d/${item}"'') bundle.contents}
        '') cfg.s6.bundles)}
  '';

  s6RcScripts = pkgs.runCommand "${hostName}-s6-rc-scripts" { } ''
        mkdir -p $out
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: svc: ''
          cat > "$out/${name}-up" <<'S6EOF'
    #!/bin/sh
    ${svc.up}
    S6EOF
          chmod 0755 "$out/${name}-up"
          ${lib.optionalString (svc.down != null) ''
          cat > "$out/${name}-down" <<'S6EOF'
    #!/bin/sh
    ${svc.down}
    S6EOF
          chmod 0755 "$out/${name}-down"
          ''}
        '') cfg.s6.oneshots)}
  '';

  s6RcCompiled = pkgs.runCommand "${hostName}-s6-rc-compiled"
    {
      nativeBuildInputs = [ armPkgs.buildPackages.s6-rc ];
    } ''
    s6-rc-compile $out ${s6RcSource}
  '';
in
{
  system.binaries = [
    { src = "${armPkgs.busybox}/bin/busybox"; dst = "bin/busybox"; }
    { src = "${armPkgs.s6}/bin"; dst = "bin"; }
    { src = "${armPkgs.s6-rc}/bin"; dst = "bin"; }
    { src = "${armPkgs.s6-rc.lib}/libexec"; dst = "bin"; }
    { src = "${armPkgs.execline}/bin"; dst = "bin"; }
    { src = "${epkgs.miniFastfetch}/bin/.fastfetch-wrapped"; dst = "usr/bin/fastfetch"; }
    { src = "${epkgs.miniHtop}/bin/htop"; dst = "usr/bin/htop"; }
  ];

  environment.etc = {
    "hostname".text = "${hostName}\n";

    "os-release".text = ''
      NAME="${hostName}"
      PRETTY_NAME="${hostName} (Nix + s6-rc)"
      ID=${hostName}
    '';

    "passwd".text = ''
      root:x:0:0:root:/root:/bin/sh
      nobody:x:65534:65534:nobody:/nonexistent:/bin/false
    '';

    "group".text = ''
      root:x:0:
      tty:x:5:
      nobody:x:65534:
    '';

    "nsswitch.conf".text = ''
      passwd: files
      group: files
      hosts: files dns
    '';

    "resolv.conf".text = "nameserver 127.0.0.1\n";

    "hosts".text = ''
      127.0.0.1	localhost
      127.0.1.1	${hostName}
    '' + lib.concatMapStrings (h: "127.0.0.1\t${h}\n") cfg.networking.dns.sinkhole;
  };

  system.build.s6RcCompiled = s6RcCompiled;
  system.build.s6RcScripts = s6RcScripts;
}
