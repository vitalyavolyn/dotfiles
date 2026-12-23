{ ... }:

let mkApp = import ./_mk-app.nix;
in
{
  den.aspects.qflipper = mkApp {
    nixos.hardware.flipperzero.enable = true;
    darwinCasks = [ "qflipper" ];
  };
}
