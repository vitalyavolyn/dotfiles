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

        # TODO: REMOVE ME
        pip-on-top = pkgs.gnomeExtensions.pip-on-top.overrideAttrs (old: {
          nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.jq ];
          postPatch = (old.postPatch or "") + ''
            jq '."shell-version" |= (. + ["51"] | unique)' metadata.json > metadata.json.new
            mv metadata.json.new metadata.json
          '';
        });
      in
      {
        services.xserver.enable = true;
        services.displayManager.gdm.enable = true;
        services.desktopManager.gnome.enable = true;

        environment.systemPackages = [
          pkgs.gnome-tweaks
        ] ++ (with pkgs.gnomeExtensions; [
          appindicator
          caffeine
          screen-rotate
          wiggly
          bluetooth-battery-meter
          window-is-ready-remover
        ]) ++ [
          pip-on-top
        ] ++ lib.optionals (hasAspect den.aspects.tailscale) [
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
