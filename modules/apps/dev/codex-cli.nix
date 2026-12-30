{ inputs, ... }:

{
  den.aspects.codex-cli.homeManager = { pkgs, ... }: {
    home.packages = [ inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex ];
  };
}
