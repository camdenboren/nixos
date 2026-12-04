{ pkgs, ... }:

{
  services.actual = {
    enable = true;

    settings = {
      hostname = "127.0.0.1";
      port = 4000;
    };
  };

  environment.systemPackages = [ pkgs.actual-cli ];

  homelab.backup.scripts.actual = ''
    actual_dir="$USER_PATH/Downloads/$(date +%Y-%m-%d)-My Finances"
    actual_zip="$SERVICES_PATH/actual.zip"
    trap 'rm -rf -- "$actual_dir"' EXIT

    ${pkgs.actual-cli}/bin/actual-cli budgets download \
      "$ACTUAL_SYNC_ID" \
      --data-dir "$USER_PATH"/Downloads
    mv "$USER_PATH"/Downloads/[0-9a-f]*-[0-9a-f]*-[0-9a-f]*-[0-9a-f]*-[0-9a-f]* \
      "$actual_dir"
    rm -f "$actual_dir/cache.sqlite"
    cd "$USER_PATH/Downloads"
    rm -f "$actual_zip"
    ${pkgs.zip}/bin/zip -r "$actual_zip" "''${actual_dir##*/}"
    chown camdenboren "$actual_zip"
  '';
}
