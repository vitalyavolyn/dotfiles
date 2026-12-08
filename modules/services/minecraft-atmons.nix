{ ... }:

{
  den.aspects.minecraft-atmons.nixos = {
    imports = [
      (import ./_minecraft-server.nix {
        name = "minecraft-atmons";
        cfSlug = "all-the-mons";
        port = 1350;
      })
    ];
  };
}
