{ ... }:

{
  den.aspects.gtk.homeManager = { pkgs, ... }: {
    home.pointerCursor = {
      enable = true;
      x11.enable = true;
      gtk.enable = true;
      package = pkgs.paper-icon-theme;
      name = "Paper";
      size = 24;
    };

    gtk = {
      enable = true;
      iconTheme = {
        package = pkgs.paper-icon-theme;
        name = "Paper";
      };
      gtk4.theme = null;
    };

    qt = {
      enable = true;
      platformTheme.name = "gtk3";
    };
  };
}
