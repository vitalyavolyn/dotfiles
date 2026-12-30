{ inputs, ... }:

{
  den.aspects.claude-code.homeManager = { pkgs, ... }: {
    home.packages = [ inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code ];
  };
}
