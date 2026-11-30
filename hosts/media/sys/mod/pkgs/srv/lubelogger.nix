{ pkgs, ... }:

{
  services.lubelogger = {
    enable = true;
    settings = {
      LOGGING__LOGLEVEL__DEFAULT = "Warning";
    };
  };

  homelab.backup.scripts.lubelogger = ''
    lubelogger_backup="$(tmpdir)"
    trap 'rm -rf -- "$lubelogger_backup"' EXIT

    mkdir -p "$lubelogger_backup/data" "$lubelogger_backup/config"
    cp /var/lib/lubelogger/data/cartracker.db "$lubelogger_backup/data/"
    cp /var/lib/lubelogger/data/config/userConfig.json \
      "$lubelogger_backup/config/"
    cd "$lubelogger_backup"
    ${pkgs.zip}/bin/zip "$SERVICES_PATH/lubelogger.zip" \
      data/cartracker.db config/userConfig.json
    chown camdenboren "$SERVICES_PATH/lubelogger.zip"
  '';
}
