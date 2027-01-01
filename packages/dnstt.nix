{ buildGoModule, fetchzip, lib }:

buildGoModule {
  pname = "dnstt";
  version = "1.20260501.0";

  src = fetchzip {
    url = "https://www.bamsoftware.com/software/dnstt/dnstt-20260501.zip";
    hash = "sha256-516XWM/dP0Ts5oFkTTGc51qcLKlRSkTGuYqNOdYbNZQ=";
  };

  vendorHash = "sha256-fWH2pwLRDemFZP3yqxG15YpvdtyIjJvpmLckhaloMvA=";

  subPackages = [ "dnstt-client" "dnstt-server" ];

  meta = {
    description = "Userspace DNS tunnel with support for DoH and DoT";
    homepage = "https://www.bamsoftware.com/software/dnstt/";
    license = lib.licenses.publicDomain;
    mainProgram = "dnstt-client";
  };
}
