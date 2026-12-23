{ den, ... }:

{
  den.aspects.gnome = { host, ... }: {
    includes = with den.aspects; [
      dconf
      gtk
    ];

    nixos =
      { lib, pkgs, ... }:
      let
        hasAspect = aspect: host.hasAspect aspect;
      in
      {
        services.xserver.enable = true;
        services.displayManager.gdm.enable = true;
        services.desktopManager.gnome.enable = true;

        environment.systemPackages = with pkgs; [
          gnome-tweaks
        ] ++ (with pkgs.gnomeExtensions; [
          appindicator
          caffeine
          screen-rotate
          wiggle
          bluetooth-battery-meter
          search-light
          window-is-ready-remover
          pip-on-top
        ]) ++ lib.optionals (hasAspect den.aspects.tailscale) [
          pkgs.gnomeExtensions.tailscale-qs
        ];

        environment.gnome.excludePackages = with pkgs; [
          gnome-tour
          epiphany
          gnome-connections
          gnome-music
        ];
      };
  };
}
