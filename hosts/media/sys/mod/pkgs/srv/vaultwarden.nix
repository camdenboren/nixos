{ config, pkgs, ... }:

{
  services.vaultwarden = {
    enable = true;
    package = pkgs.vaultwarden-postgresql;
    dbBackend = "postgresql";

    # `nginx.nix` adds the shared ACME cert
    configureNginx = true;
    configurePostgres = true;
    domain = "vault.home.local";

    environmentFile = config.sops.secrets.vaultwarden.path;

    config = {
      SIGNUPS_ALLOWED = false;
      _ENABLE_SMTP = false;
      ROCKET_ADDRESS = "127.0.0.1";
      ROCKET_PORT = 8222;
      ROCKET_LOG = "critical";
    };
  };

  homelab.backup.scripts.vaultwarden = ''
    vw_backup="$(tmpdir)"
    trap 'rm -rf -- "$vw_backup"' EXIT

    ${pkgs.gnutar}/bin/tar -C /var/lib/bitwarden_rs -cf - . \
      | ${pkgs.gnutar}/bin/tar -C "$vw_backup" -xf -
    pg_dump_local vaultwarden
    tar_gz_dir "$vw_backup" "$SERVICES_PATH/vaultwarden.tar.gz"
  '';
}
