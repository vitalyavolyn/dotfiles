{ lib }:

{
  homelab = import ./homelab.nix { inherit lib; };
  sshKeys = import ./ssh-keys.nix;
}
