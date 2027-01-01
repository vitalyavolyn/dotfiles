{ den, ... }:

{
  den.hosts.aarch64-darwin.applin.users.vitalya = { };

  den.aspects.applin = {
    includes = with den.aspects; [
      base-darwin
      dev
      ghostty
      tailscale
      beszel-agent
      vlc
      streaming
      minecraft
      messaging
      spotify
      krita
      obsidian
      claude-desktop
      chatgpt-desktop
      gemini-desktop
      helium
      todoist
      work-cal-export
      proxy-clients
    ];

    darwin = {
      homebrew = {
        casks = [
          "microsoft-teams"
          "tunnelblick"
          "bitwarden"
          "cyberduck"
          "wireshark-app"
          "plex"

          # TODO: cross platform logitech module
          "logi-options+"
        ];

        brews = [
          "mole"
        ];
      };

      system.stateVersion = 4;
    };

    homeManager = { pkgs, ... }: {
      home = {
        stateVersion = "24.05";
        packages = with pkgs; [
          jdk
          (python3.withPackages (p: [ p.numpy p.requests ]))
        ];
      };
    };
  };
}
