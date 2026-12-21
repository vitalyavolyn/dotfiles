{ lib }:

{
  homelab = import ./homelab.nix { inherit lib; };
  mkEmbeddedSystem = import ./embedded { inherit lib; };
  sshKeys = import ./ssh-keys.nix;
}
