{ cacert, dig, lib, writers }:

writers.writePython3Bin "find-ports"
{
  flakeIgnore = [ "E501" ];
  makeWrapperArgs = [
    "--set"
    "SSL_CERT_FILE"
    "${cacert}/etc/ssl/certs/ca-bundle.crt"
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [ dig ])
  ];
}
  (builtins.readFile ./find-ports.py)
