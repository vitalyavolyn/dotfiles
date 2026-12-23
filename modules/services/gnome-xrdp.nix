{ ... }:

{
  den.aspects.gnome-xrdp.nixos = { pkgs, ... }: {
    services.gnome.gnome-remote-desktop.enable = true;

    services.xrdp.enable = true;
    services.xrdp.defaultWindowManager = "${pkgs.gnome-session}/bin/gnome-session";
    services.xrdp.openFirewall = true;

    environment.systemPackages = with pkgs; [
      gnome-session
    ];
  };
}
