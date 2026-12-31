let
  vitalya = import ../lib/ssh-keys.nix;

  porygon = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL4f7e//awLVJfJ3bF3LTOpUJMutL1utX1n59IhEfmC6";
  applin = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICOaxeBviEzDK8dORcoynD92597h9BUrk3Mw3r8TsgIK";
  luxray = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIOQusNBR22rntTIJao2YGvrfxutxAuaaWybufLEM362";
  tynamo = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPv60/MCIjY3P3oBh+q4uCqjSKoQY4mvNwVjOvWC/fuo";

  systems = [ porygon applin luxray ];
in
{
  "curseforge-token.age".publicKeys = vitalya ++ systems;
  "paperless-password.age".publicKeys = vitalya ++ systems;

  # CLOUDFLARE_DNS_API_TOKEN=<token with Zone:Read + DNS:Edit scoped to eepo.boo>
  # Used by security.acme on porygon for the *.eepo.boo wildcard cert
  "cloudflare-acme.age".publicKeys = vitalya ++ [ porygon luxray ];

  # Cloudflare Tunnel credentials JSON from: cloudflared tunnel create ha-tunnel
  # Used by cloudflared on luxray
  "cloudflared-credentials.age".publicKeys = vitalya ++ [ luxray ];

  # Forgejo Actions runner registration token, from Forgejo's admin panel
  # (Site Administration -> Actions -> Runners -> Create new Runner).
  "forgejo-runner-token.age".publicKeys = vitalya ++ [ porygon ];

  # Forgejo Actions runner registration token for the x86_64 runner on luxray
  "forgejo-runner-token-shinx.age".publicKeys = vitalya ++ [ luxray ];

  "miniflux-admin.age".publicKeys = vitalya ++ [ luxray ];
  "larapaper-env.age".publicKeys = vitalya ++ [ luxray ];
  "paperless-concierge-env.age".publicKeys = vitalya ++ [ luxray ];
  "paperless-oidc.age".publicKeys = vitalya ++ [ luxray ];
  "pocket-id-encryption-key.age".publicKeys = vitalya ++ [ luxray ];
  "umami-app-secret.age".publicKeys = vitalya ++ [ porygon ];
}
