_:

let
  baseDomain = "home.local";
in
{
  imports = [ ./module.nix ];

  services.will-be-done = {
    enable = true;
    port = 3001;
    nginx = {
      enable = true;
      forceSSL = true;
      serverName = "todo.${baseDomain}";
    };
  };

  homelab.backup.scripts.will-be-done = ''
    will_be_done_backup="$(tmpdir)"
    trap 'rm -rf -- "$will_be_done_backup"' EXIT

    # WAL-mode SQLite; `.backup` stays consistent while the server runs,
    # and each user/space database is a separate file
    mkdir -p "$will_be_done_backup/db"
    for db in /var/lib/will-be-done/db/*.sqlite; do
      [ -e "$db" ] || continue
      sqlite_backup "$db" "$will_be_done_backup/db/$(basename "$db")"
    done
    tar_gz_dir "$will_be_done_backup/db" "$SERVICES_PATH/will-be-done-db.tar.gz"

    # attachments only exist after the first upload
    if [ -d /var/lib/will-be-done/attachments ]; then
      tar_gz_dir /var/lib/will-be-done/attachments \
        "$SERVICES_PATH/will-be-done-attachments.tar.gz"
    fi
  '';
}
