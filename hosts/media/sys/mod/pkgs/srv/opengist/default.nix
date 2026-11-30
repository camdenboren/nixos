{ pkgs, ... }:

{
  imports = [ ./module.nix ];

  services.opengist = {
    enable = true;
    externalUrl = "https://gist.home.local";
    settings."log-level" = "info";
  };

  homelab.backup.scripts.opengist = ''
    opengist_backup="$(tmpdir)"
    trap 'rm -rf -- "$opengist_backup"' EXIT

    ${pkgs.gnutar}/bin/tar -C /var/lib/opengist \
      --exclude='./opengist.db*' \
      -cf - . \
      | ${pkgs.gnutar}/bin/tar -C "$opengist_backup" -xf -
    sqlite_backup /var/lib/opengist/opengist.db \
      "$opengist_backup/opengist.db"
    chown opengist:opengist "$opengist_backup/opengist.db"
    tar_gz_dir "$opengist_backup" "$SERVICES_PATH/opengist.tar.gz"
  '';
}
