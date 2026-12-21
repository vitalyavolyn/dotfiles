{ pkgs, armPkgs }:

let
  tailscaleTags = [
    "ts_include_cli"
    "ts_omit_ace"
    "ts_omit_acme"
    "ts_omit_advertiseexitnode"
    "ts_omit_advertiseroutes"
    "ts_omit_appconnectors"
    "ts_omit_aws"
    "ts_omit_bakedroots"
    "ts_omit_bird"
    "ts_omit_c2n"
    "ts_omit_cachenetmap"
    "ts_omit_captiveportal"
    "ts_omit_capture"
    "ts_omit_cliconndiag"
    "ts_omit_clientmetrics"
    "ts_omit_clientupdate"
    "ts_omit_cloud"
    "ts_omit_colorable"
    "ts_omit_completion"
    "ts_omit_completion_scripts"
    "ts_omit_conn25"
    "ts_omit_dbus"
    "ts_omit_debug"
    "ts_omit_debugeventbus"
    "ts_omit_debugportmapper"
    "ts_omit_desktop_sessions"
    "ts_omit_dns"
    "ts_omit_doctor"
    "ts_omit_drive"
    "ts_omit_flashappliance"
    "ts_omit_gro"
    "ts_omit_health"
    "ts_omit_hujsonconf"
    "ts_omit_identityfederation"
    "ts_omit_iptables"
    "ts_omit_kube"
    "ts_omit_linkspeed"
    "ts_omit_linuxdnsfight"
    "ts_omit_listenrawdisco"
    "ts_omit_logtail"
    "ts_omit_netlog"
    "ts_omit_netstack"
    "ts_omit_networkmanager"
    "ts_omit_oauthkey"
    "ts_omit_outboundproxy"
    "ts_omit_peerapiclient"
    "ts_omit_peerapiserver"
    "ts_omit_portlist"
    "ts_omit_portmapper"
    "ts_omit_posture"
    "ts_omit_qrcodes"
    "ts_omit_relayserver"
    "ts_omit_remoteconfig"
    "ts_omit_resolved"
    "ts_omit_routecheck"
    "ts_omit_runtimemetrics"
    "ts_omit_sdnotify"
    "ts_omit_serve"
    "ts_omit_serviceclientprefs"
    "ts_omit_ssh"
    "ts_omit_synology"
    "ts_omit_syslog"
    "ts_omit_syspolicy"
    "ts_omit_systray"
    "ts_omit_taildrop"
    "ts_omit_tailnetlock"
    "ts_omit_tap"
    "ts_omit_tpm"
    "ts_omit_tundevstats"
    "ts_omit_useexitnode"
    "ts_omit_useproxy"
    "ts_omit_usermetrics"
    "ts_omit_useroutes"
    "ts_omit_wakeonlan"
    "ts_omit_webbrowser"
    "ts_omit_webclient"
  ];

  miniTailscale = pkgs.buildGoModule {
    pname = "tailscale-whismur";
    inherit (pkgs.tailscale) version src vendorHash;
    subPackages = [ "cmd/tailscaled" ];
    doCheck = false;
    tags = tailscaleTags;
    ldflags = [ "-s" "-w" ];
    preBuild = ''
      export GOOS=linux
      export GOARCH=arm
      export GOARM=7
      export CGO_ENABLED=0
    '';
    postInstall = ''
      if [ -f $out/bin/linux_arm/tailscaled ]; then
        mv $out/bin/linux_arm/tailscaled $out/bin/tailscaled
        rmdir $out/bin/linux_arm
      fi
    '';
  };

  miniLibrespot = (armPkgs.librespot.override {
    withALSA = true;
    withPulseAudio = false;
    withPortAudio = false;
    withRodio = false;
    withAvahi = false;
    withMDNS = true;
  }).overrideAttrs (_: {
    CARGO_PROFILE_RELEASE_OPT_LEVEL = "z";
    CARGO_PROFILE_RELEASE_LTO = "true";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1";
    CARGO_PROFILE_RELEASE_PANIC = "abort";
    CARGO_PROFILE_RELEASE_STRIP = "true";
    doCheck = false;
  });

  miniChrony = armPkgs.chrony.override {
    gnutls = null;
    libedit = null;
  };

  miniWpaSupplicant = armPkgs.wpa_supplicant.override {
    dbusSupport = false;
    withPcsclite = false;
    withReadline = false;
  };

  miniHtop = armPkgs.htop.override {
    sensorsSupport = false;
    systemdSupport = false;
  };

  miniFastfetch = armPkgs.fastfetch.overrideAttrs (_: {
    buildInputs = [ armPkgs.yyjson ];
    doInstallCheck = false;
    cmakeFlags = [
      "-DENABLE_SYSTEM_YYJSON=ON"
      "-DENABLE_VULKAN=OFF"
      "-DENABLE_WAYLAND=OFF"
      "-DENABLE_XCB_RANDR=OFF"
      "-DENABLE_XRANDR=OFF"
      "-DENABLE_DRM=OFF"
      "-DENABLE_DRM_AMDGPU=OFF"
      "-DENABLE_GIO=OFF"
      "-DENABLE_DCONF=OFF"
      "-DENABLE_DBUS=OFF"
      "-DENABLE_XFCONF=OFF"
      "-DENABLE_SQLITE3=OFF"
      "-DENABLE_RPM=OFF"
      "-DENABLE_IMAGEMAGICK7=OFF"
      "-DENABLE_IMAGEMAGICK6=OFF"
      "-DENABLE_CHAFA=OFF"
      "-DENABLE_ZLIB=OFF"
      "-DENABLE_EGL=OFF"
      "-DENABLE_GLX=OFF"
      "-DENABLE_OSMESA=OFF"
      "-DENABLE_OPENCL=OFF"
      "-DENABLE_FREETYPE=OFF"
      "-DENABLE_PULSE=OFF"
      "-DENABLE_DDCUTIL=OFF"
      "-DENABLE_ELF=OFF"
      "-DENABLE_LIBZFS=OFF"
    ];
  });
in
{
  inherit miniTailscale miniLibrespot miniChrony miniWpaSupplicant miniHtop miniFastfetch;
}
