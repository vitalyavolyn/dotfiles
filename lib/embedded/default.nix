{ lib }:

{ pkgs
, armPkgs
, modules
,
}:

lib.evalModules {
  specialArgs = {
    inherit pkgs armPkgs;
  };
  modules = [
    ./options.nix
    ./s6.nix
    ./services.nix
    ./rootfs.nix
  ] ++ modules;
}
