{ config, ... }:

{
  services.homebox = {
    enable = true;
    database.createLocally = true;
    secrets.HBOX_AUTH_API_KEY_PEPPER = config.sops.secrets.homebox.path;
  };

  homelab.backup.scripts.homebox = ''
    pg_dump_local homebox
    tar_gz_dir /var/lib/homebox "$SERVICES_PATH/homebox-files.tar.gz"
  '';
}
