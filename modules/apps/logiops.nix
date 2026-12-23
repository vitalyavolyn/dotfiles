{ ... }:

{
  den.aspects.logiops.nixos = { pkgs, ... }:
    let
      inherit ((pkgs.formats.libconfig { }).lib) mkArray mkFloat mkHex;
      keypress = keys: { type = "Keypress"; keys = mkArray keys; };
    in
    {
      services.logiops = {
        enable = true;
        config = {
          io_timeout = mkFloat "60000.0";
          workers = 16;

          devices = [{
            name = "MX Master 3S";

            thumbwheel = {
              divert = true;
              invert = false;
              left = {
                mode = "OnInterval";
                interval = 1;
                action = keypress [ "KEY_VOLUMEDOWN" ];
              };
              right = {
                mode = "OnInterval";
                interval = 1;
                action = keypress [ "KEY_VOLUMEUP" ];
              };
            };

            buttons = [{
              # Gesture button (large thumb button)
              cid = mkHex "0xc3";
              action = {
                type = "Gestures";
                gestures = [
                  {
                    direction = "Left";
                    mode = "OnRelease";
                    action = keypress [ "KEY_LEFTMETA" "KEY_PAGEDOWN" ];
                  }
                  {
                    direction = "Right";
                    mode = "OnRelease";
                    action = keypress [ "KEY_LEFTMETA" "KEY_PAGEUP" ];
                  }
                ];
              };
            }];
          }];
        };
      };
    };
}
