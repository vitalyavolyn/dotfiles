{ ... }:

{
  den.aspects.claude-remote-control.nixos = { pkgs, ... }: {
    systemd.services.claude-remote-control = {
      description = "Claude Code Remote Control";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "vitalya";
        WorkingDirectory = "/home/vitalya/rc";
        Environment = [
          "HOME=/home/vitalya"
          "PATH=/etc/profiles/per-user/vitalya/bin:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin"
        ];
        ExecStart = "${pkgs.claude-code}/bin/claude --permission-mode auto remote-control --spawn=same-dir";
        Restart = "always";
        RestartSec = 5;
      };
    };
  };
}
