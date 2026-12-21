{ den, inputs, ... }:

{
  den.hosts.x86_64-linux.whismur.class = "embedded";

  den.aspects.whismur = {
    includes = with den.aspects; [
      ssh-server
      tailscale
    ];

    embedded = {
      imports = [ ./hardware.nix ];

      networking.ntp.servers = [
        "time1.google.com"
        "time2.google.com"
        "time3.google.com"
        "time4.google.com"
      ];

      users.users.root.openssh.authorizedKeys.keys = inputs.self.lib.sshKeys;
    };
  };
}
