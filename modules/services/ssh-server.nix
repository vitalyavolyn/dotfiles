{ ... }:

{
  den.aspects.ssh-server = {
    nixos = { ... }: {
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "prohibit-password";
        };
      };
    };

    embedded.services.dropbear.enable = true;
  };
}
