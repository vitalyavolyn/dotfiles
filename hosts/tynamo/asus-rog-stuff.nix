{ config, pkgs, ... }:

{
  boot.extraModprobeConfig = ''
    options asus_nb_wmi tablet_mode_sw=3
    options nvidia NVreg_EnableS0ixPowerManagement=1
  '';

  # built-in keyboard is USB, so mark it internal for tablet mode to disable it
  environment.etc."libinput/local-overrides.quirks".text = ''
    [ ASUS ROG Flow X13 built-in keyboard ]
    MatchUdevType=keyboard
    MatchVendor=0x0B05
    MatchProduct=0x19B6
    AttrKeyboardIntegration=internal
  '';

  services.supergfxd.enable = true;
  services.asusd = {
    enable = true;
  };
  services.lact.enable = true;

  # enable nvml
  services.beszel.agent = {
    package = pkgs.beszel.overrideAttrs (old: { tags = old.tags ++ [ "glibc" ]; });
    environment = {
      GPU_COLLECTOR = "nvml,amd_sysfs";
      LD_LIBRARY_PATH = "/run/opengl-driver/lib";
    };
  };

  hardware.sensor.iio.enable = true;

  nixpkgs.config.nvidia.acceptLicense = true;

  hardware.graphics.enable = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    dynamicBoost.enable = true;

    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
      nvidiaBusId = "PCI:1:0:0";
      amdgpuBusId = "PCI:8:0:0";
    };
  };

  home-manager.users.vitalya = {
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
          command = "asusctl profile next";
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
}
