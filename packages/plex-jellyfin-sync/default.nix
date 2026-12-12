{ writers }:

writers.writePython3Bin "plex-jellyfin-sync" {
  doCheck = false;
} (builtins.readFile ./plex-jellyfin-sync.py)
