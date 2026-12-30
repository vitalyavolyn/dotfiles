{ inputs, ... }:

let mkApp = import ./_mk-app.nix;
in
{
  den.aspects.claude-desktop = mkApp {
    home = { pkgs, ... }: {
      home.packages = [ inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop ];
    };
  };
}
