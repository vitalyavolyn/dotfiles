{ lib, ... }:

{
  den.aspects.darwin = {
    darwin = { pkgs, ... }: {
      programs.nh.enable = true;

      security.pam.services.sudo_local.touchIdAuth = true;
      system.defaults.NSGlobalDomain.ApplePressAndHoldEnabled = false;
    };

    homeManager.programs.zsh.shellAliases.nbs = lib.mkForce "nh darwin switch";
  };
}
