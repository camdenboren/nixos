{ pkgs, ... }:

{
  services.jellyfin = {
    enable = true;
  };

  homelab.backup.scripts.jellyfin = ''
    cd /var/lib/jellyfin/data/backups/
    cp -f \
      "$(${pkgs.coreutils}/bin/ls -AFt \
        | ${pkgs.gnugrep}/bin/grep -v '/$' \
        | ${pkgs.coreutils}/bin/head -1)" \
      "$SERVICES_PATH/jellyfin.zip"
  '';
}
