{ config, pkgs, ... }:

{
  hardware.cpu.amd.ryzen-smu.enable = true;

  # having some random shutdowns. true undervolt (--set-coall) is firmware-locked,
  # so capping power/thermal limits instead. stapm is a minutes-long average: at 20W
  # sustained load lost ~25% cpu clock after a minute while sitting at 63C.
  # slow/fast cap short spikes, which stapm ignores (firmware allows 80W).
  # only on AC, so the quiet profile keeps its own limits on battery.
  systemd.services.cpu-power-limits = {
    description = "Apply conservative CPU power/thermal limits";
    after = [ "asusd.service" ];
    serviceConfig = {
      Type = "oneshot";
      LogLevelMax = "notice";
    };
    script = ''
      ${config.systemd.package}/bin/systemd-ac-power || exit 0
      exec ${pkgs.ryzenadj}/bin/ryzenadj --tctl-temp=85 \
        --stapm-limit=30000 --slow-limit=40000 --fast-limit=45000
    '';
  };

  systemd.timers.cpu-power-limits = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "15s";
      OnUnitActiveSec = "15s";
      AccuracySec = "1s";
    };
  };
}
