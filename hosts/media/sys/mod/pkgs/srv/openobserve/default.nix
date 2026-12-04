{ pkgs, config, ... }:

{
  # unmerged module from https://github.com/NixOS/nixpkgs/pull/555962
  imports = [ ./module.nix ];
  services.openobserve = {
    enable = true;
    package = pkgs.openobserve.overrideAttrs (old: {
      # link aws-lc-sys against nixpkgs' AWS-LC instead of building/
      # vendoring its own
      buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.aws-lc ];
    });
    environmentFile = config.sops.secrets.openobserve.path;
    settings = {
      ZO_TELEMETRY = false;
      # keep SSRF protection; allow only the local ntfy ingress
      ZO_SSRF_ALLOWED_HOSTS = "ntfy.home.local";
      ZO_SSRF_ALLOWED_CIDRS = "127.0.0.1/32";
      ZO_COMPACT_DATA_RETENTION_DAYS = 7;
    };
  };

  homelab.backup.scripts.openobserve = ''
    sqlite_backup /var/lib/openobserve/db/metadata.sqlite \
      "$SERVICES_PATH/openobserve.sqlite"
  '';
}
