{ den, ... }:

{
  den.aspects.dev = {
    includes = with den.aspects; [ dev-db zed claude-code antigravity-cli pi-coding-agent ];
    homeManager = { pkgs, ... }: {
      home.packages = with pkgs; [ gnumake nixf gh ];
    };
  };
}
