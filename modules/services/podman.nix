{ ... }:

{
  den.aspects.podman.nixos = { ... }: {
    virtualisation.podman = {
      enable = true;
      autoPrune.enable = true;
      dockerCompat = true;
    };

    virtualisation.oci-containers.backend = "podman";

    # force non tailscale dns for it to work at all
    virtualisation.containers.containersConf.settings.containers.dns_servers = [
      "1.1.1.1"
      "9.9.9.9"
    ];

    # i hate networking
    networking.firewall.trustedInterfaces = [ "podman+" ];
  };
}
