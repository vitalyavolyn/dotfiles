{ ... }:

{
  den.aspects.pi-coding-agent.homeManager = { pkgs, ... }: {
    home.packages = [ pkgs.pi-coding-agent ];
  };
}
