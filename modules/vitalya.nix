{ inputs, ... }:

{
  den.aspects.vitalya = { user, ... }: {
    user.openssh.authorizedKeys.keys = inputs.self.lib.sshKeys;

    os.nix.settings.trusted-users = [ user.userName ];

    nixos = {
      users.users.${user.userName} = {
        # wheel/networkmanager come from Den's primary-user battery.
        extraGroups = [ "docker" "video" "input" "audio" ];
        createHome = true;
      };

      security.sudo.wheelNeedsPassword = false;
    };
  };
}
