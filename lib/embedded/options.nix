{ lib, ... }:

let
  inherit (lib) mkOption types;
in
{
  options = {
    networking = {
      hostName = mkOption {
        type = types.str;
        default = "whismur";
      };

      dns = {
        forwarders = mkOption {
          type = types.listOf types.str;
          default = [ "1.1.1.1" "9.9.9.9" ];
        };
        sinkhole = mkOption {
          type = types.listOf types.str;
          default = [ ];
        };
        blackholeCidrs = mkOption {
          type = types.listOf types.str;
          default = [ ];
        };
      };

      ntp.servers = mkOption {
        type = types.listOf types.str;
        default = [ "time1.google.com" "time2.google.com" ];
      };
    };

    users.users.root.openssh.authorizedKeys.keys = mkOption {
      type = types.listOf types.str;
      default = [ ];
    };

    services = {
      dropbear.enable = mkOption {
        type = types.bool;
        default = false;
      };
      adbdNet.enable = mkOption {
        type = types.bool;
        default = true;
      };
      tailscale.enable = mkOption {
        type = types.bool;
        default = false;
      };
      spotify.enable = mkOption {
        type = types.bool;
        default = true;
      };
      quasar = {
        enable = mkOption {
          type = types.bool;
          default = true;
        };
        blockOta = mkOption {
          type = types.bool;
          default = true;
        };
        disableTelemetry = mkOption {
          type = types.bool;
          default = true;
        };
        maxStoredWifiNetworks = mkOption {
          type = types.int;
          default = 10;
        };
      };
    };

    s6 = {
      oneshots = mkOption {
        default = { };
        type = types.attrsOf (types.submodule {
          options = {
            up = mkOption { type = types.lines; };
            down = mkOption {
              type = types.nullOr types.lines;
              default = null;
            };
            dependencies = mkOption {
              type = types.listOf types.str;
              default = [ ];
            };
          };
        });
      };

      longruns = mkOption {
        default = { };
        type = types.attrsOf (types.submodule {
          options = {
            run = mkOption { type = types.lines; };
            dependencies = mkOption {
              type = types.listOf types.str;
              default = [ ];
            };
          };
        });
      };

      bundles = mkOption {
        default = { };
        type = types.attrsOf (types.submodule {
          options = {
            contents = mkOption {
              type = types.listOf types.str;
              default = [ ];
            };
          };
        });
      };
    };

    environment.etc = mkOption {
      default = { };
      type = types.attrsOf (types.submodule {
        options = {
          text = mkOption { type = types.str; };
          mode = mkOption {
            type = types.str;
            default = "0644";
          };
        };
      });
    };

    system = {
      binaries = mkOption {
        default = [ ];
        type = types.listOf (types.submodule {
          options = {
            src = mkOption { type = types.str; };
            dst = mkOption { type = types.str; };
          };
        });
      };

      vendorTrees = mkOption {
        default = [ ];
        type = types.listOf types.package;
      };

      extraLibDirs = mkOption {
        default = [ ];
        type = types.listOf types.str;
      };

      extraRootfsCommands = mkOption {
        default = "";
        type = types.lines;
      };

      ubifs = {
        minIoSize = mkOption {
          type = types.int;
          default = 2048;
        };
        lebSize = mkOption {
          type = types.int;
          default = 126976;
        };
        maxLebCnt = mkOption {
          type = types.int;
          default = 596;
        };
      };

      build = mkOption {
        type = types.attrsOf types.package;
        default = { };
      };
    };

    nixpkgs = mkOption {
      type = types.attrsOf types.anything;
      default = { };
    };
  };
}
