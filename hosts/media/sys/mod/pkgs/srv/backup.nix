{
  config,
  lib,
  pkgs,
  ...
}:

# each service contributes its bespoke commands via
# `homelab.backup.scripts.<name>`; this module owns the shared helpers, drive
# discovery, trap/notification handling, and the order jobs are chained in.
# host-wide files (documents/media/cemu saves) are declared below too, since
# they aren't owned by a service module
#
# as this is a mirror-only backup, there's significant room for improvement
# in implementing snapshot-based backups; this at least provides a quick way to
# protect against hard drive failures or network attacks (the backup drive is
# offline), however, so it's better than nothing
let
  cfg = config.homelab.backup;

  # local opt-in, so a fresh media can't wipe the drive with `--delete`
  armPath = "/var/lib/backup/armed";
  # drive's ID_SERIAL (full form, not ID_SERIAL_SHORT), from
  # `udevadm info --query=property --name=/dev/sdX`
  backupSerial = "WDC_WD140EDGZ-11B2DA2_6AGR8YAT";

  helpers = ''
    log_start() {
      printf '\033[36m[backup:%s] Starting...\033[0m\n' "$1"
    }

    log_done() {
      printf '\033[32m[backup:%s] Succeeded.\033[0m\n' "$1"
    }

    log_success() {
      printf '\033[32m[backup] %s\033[0m\n' "$1"
    }

    log_warn() {
      printf '\033[33m[backup] %s\033[0m\n' "$1" >&2
    }

    log_error() {
      printf '\033[31m[backup] %s\033[0m\n' "$1" >&2
    }

    # runs one service snippet in a subshell, so services can freely `cd`,
    # define temporary variables, and clean up without leaking state. the ERR
    # trap is cleared inside the subshell so a failure exits that subshell and
    # triggers the parent trap exactly once (`set -E` below)
    run_backup() {
      local name=$1 fn=$2
      log_start "$name"
      ( trap - ERR; "$fn" )
      log_done "$name"
    }

    tmpdir() {
      "${pkgs.coreutils}/bin/mktemp" -d "$@"
    }

    # rsync_mirror <src> <dest> [extra rsync args...]
    rsync_mirror() {
      local src=$1 dest=$2
      shift 2
      "${pkgs.coreutils}/bin/mkdir" -p "$dest"
      "${pkgs.rsync}/bin/rsync" -avuP --delete "$@" "$src" "$dest"
    }

    rsync_mirror_checksum() {
      local src=$1 dest=$2
      shift 2
      "${pkgs.coreutils}/bin/mkdir" -p "$dest"
      "${pkgs.rsync}/bin/rsync" -cavuP --delete "$@" "$src" "$dest"
    }

    # sqlite_backup <source.db> <dest.db>
    sqlite_backup() {
      local src=$1 dest=$2
      "${pkgs.coreutils}/bin/mkdir" -p "$(dirname "$dest")"
      "${pkgs.sqlite}/bin/sqlite3" "$src" ".backup '$dest'"
    }

    # pg_dump_local <database> [dest]; defaults to Services/<database>.sql.
    pg_dump_local() {
      local db=$1
      local dest="''${2:-$SERVICES_PATH/$db.sql}"
      "${pkgs.coreutils}/bin/mkdir" -p "$(dirname "$dest")"
      "${pkgs.util-linux}/bin/runuser" -u postgres -- \
        "${pkgs.postgresql}/bin/pg_dump" -U postgres "$db" > "$dest"
    }

    # pg_dump_container <container> <user> <database> <dest>
    pg_dump_container() {
      local container=$1 user=$2 db=$3 dest=$4
      "${pkgs.coreutils}/bin/mkdir" -p "$(dirname "$dest")"
      "${pkgs.podman}/bin/podman" exec -i "$container" \
        pg_dump -U "$user" -d "$db" > "$dest"
    }

    # podman_volume_backup <volume> <dest.tar>
    podman_volume_backup() {
      local volume=$1 dest=$2
      "${pkgs.coreutils}/bin/mkdir" -p "$(dirname "$dest")"
      "${pkgs.podman}/bin/podman" volume export "$volume" -o "$dest"
    }

    # Archive the contents of a directory (not the directory itself).
    tar_gz_dir() {
      local src=$1 dest=$2
      "${pkgs.coreutils}/bin/mkdir" -p "$(dirname "$dest")"
      "${pkgs.gnutar}/bin/tar" -C "$src" \
        --use-compress-program="${pkgs.gzip}/bin/gzip" -cf "$dest" .
    }

    tar_zst_dir() {
      local src=$1 dest=$2 tmp
      tmp="$dest.tmp"
      "${pkgs.coreutils}/bin/mkdir" -p "$(dirname "$dest")"
      "${pkgs.gnutar}/bin/tar" -C "$src" -cf - . \
        | "${pkgs.zstd}/bin/zstd" -T0 -q -f -o "$tmp"
      "${pkgs.coreutils}/bin/mv" -f "$tmp" "$dest"
    }
  '';

  # Find the drive's mount via its udev ID_SERIAL; don't hardcode the mount
  # path since udisks2 may suffix it. polls, as udev fires before automount.
  mountResolve = ''
    if [[ ! -f "${armPath}" ]]; then
      log_warn "Not armed at ${armPath}, skipping."
      exit 0
    fi

    find_drive_mnt() {
      for src in $(${pkgs.util-linux}/bin/findmnt -rn -o SOURCE \
        | ${pkgs.gnugrep}/bin/grep '^/dev/' || true); do
        src="''${src%%\[*}"
        if [[ "$(${pkgs.systemd}/bin/udevadm info -q property --name "$src" \
          2>/dev/null \
          | ${pkgs.gnugrep}/bin/grep -Fx "ID_SERIAL=${backupSerial}" \
          || true)" ]]; then
          tgt="$(${pkgs.util-linux}/bin/findmnt -rn -o TARGET --source "$src")"
          # prefer udisks' mount if the drive has multiple partition mounts
          echo "$tgt" | ${pkgs.gnugrep}/bin/grep -m1 '^/run/' \
            || echo "$tgt" | ${pkgs.coreutils}/bin/head -n1
          return 0
        fi
      done
      return 1
    }

    BACKUP_PATH=""
    for _ in {1..30}; do
      if m="$(find_drive_mnt)" && [[ -n "$m" ]]; then
        BACKUP_PATH="$m"
        break
      fi
      sleep 1
    done
    if [[ -z "$BACKUP_PATH" ]]; then
      log_warn "Drive not mounted, skipping."
      exit 0
    fi
  '';

  # explicit ordering: lower priority first, then attribute-name order. host
  # data mirrors use a higher priority so service exports/dumps run first
  jobNames = lib.sort (
    a: b:
    let
      pa = cfg.scriptPriority.${a} or 0;
      pb = cfg.scriptPriority.${b} or 0;
    in
    if pa == pb then a < b else pa < pb
  ) (builtins.attrNames cfg.scripts);

  # one shell function per contributed script. index-based names avoid any
  # shell quoting or collision issues with arbitrary attrset keys; the service
  # name is only passed to run_backup as an escaped argument for logging
  jobFunctions = lib.concatStringsSep "\n\n" (
    lib.imap0 (i: name: ''
      backup_job_${toString i}() {
      ${cfg.scripts.${name}}
      }
    '') jobNames
  );

  jobRuns = lib.concatStringsSep "\n" (
    lib.imap0 (i: name: "run_backup ${lib.escapeShellArg name} backup_job_${toString i}") jobNames
  );

  script = ''
    set -Eeuo pipefail

    ${helpers}

    failed() {
      log_error "FAILED."
      ${pkgs.curl}/bin/curl -d "Backup failed" -L \
        https://ntfy.home.local/"$NTFY_TOPIC" || true
      exit 1
    }
    trap 'failed' ERR

    HDD_PATH=/mnt/media
    MAIN_IP=192.168.1.88
    USER_PATH=/home/camdenboren

    ${mountResolve}

    BACKUPS_PATH="$BACKUP_PATH/backups"
    SERVICES_PATH="$BACKUPS_PATH/Services"
    DOCUMENTS_PATH="$BACKUPS_PATH/Documents"
    MUSIC_PATH="$BACKUPS_PATH/music"
    MEDIA_PATH="$BACKUP_PATH/media"
    mkdir -p "$SERVICES_PATH" "$DOCUMENTS_PATH" "$MUSIC_PATH" "$MEDIA_PATH"

    ${jobFunctions}

    ${jobRuns}

    log_success "Succeeded."
    ${pkgs.curl}/bin/curl -d "Backup succeeded" -L \
      https://ntfy.home.local/"$NTFY_TOPIC"
  '';
in
{
  options.homelab.backup = {
    scripts = lib.mkOption {
      type = lib.types.attrsOf lib.types.lines;
      default = { };
      description = ''
        Per-service backup snippets, keyed by service name. Each runs in its own
        subshell after the backup drive is resolved, with the shared helpers in
        backup.nix available (`rsync_mirror`, `sqlite_backup`, `pg_dump_local`,
        `pg_dump_container`, `podman_volume_backup`, `tar_gz_dir`, `tar_zst_dir`,
        and the `$SERVICES_PATH`/`$DOCUMENTS_PATH`/`$MEDIA_PATH` variables).
      '';
    };

    scriptPriority = lib.mkOption {
      type = lib.types.attrsOf lib.types.int;
      default = { };
      description = ''
        Optional integer run order for entries in `homelab.backup.scripts`.
        Lower values run first; equal values are sorted by attribute name.
        Defaults to 0.
      '';
    };
  };

  config = {
    homelab.backup.scripts = {
      cemu = ''
        mkdir -p "$SERVICES_PATH/Cemu"
        cd "$USER_PATH"/.local/share/Cemu/mlc01/usr/save/00050000
        ${pkgs.zip}/bin/zip -r "$SERVICES_PATH/Cemu/zelda.zip" 1019e500
      '';

      documents = ''
        for dir in "Assrtd Docs" Books Finance Fitness Resumes "Self Study"; do
          rsync_mirror_checksum "$USER_PATH/Documents/$dir/" \
            "$DOCUMENTS_PATH/$dir/"
        done

        for db in playlists profiles; do
          rsync_mirror_checksum "$USER_PATH/.config/FreeTube/$db.db" \
            "$DOCUMENTS_PATH/FreeTube/"
        done
      '';

      media = ''
        rsync_mirror_checksum \
          camdenboren@"$MAIN_IP":. \
          "$MUSIC_PATH/" \
          -e "${pkgs.openssh}/bin/ssh -i /root/.ssh/backup-main -o BatchMode=yes -o IdentitiesOnly=yes"

        rsync_mirror_checksum "$HDD_PATH/Pictures/" "$MEDIA_PATH/Pictures/"
        for dir in Captures Shows Movies Music; do
          rsync_mirror "$HDD_PATH/$dir/" "$MEDIA_PATH/$dir/"
        done
      '';
    };

    # service jobs default to 0; run host-wide mirrors after them
    homelab.backup.scriptPriority = {
      cemu = 100;
      documents = 100;
      media = 100;
    };

    systemd = {
      services = {
        backup = {
          description = "Backup all Homelab services and files";
          inherit script;

          serviceConfig = {
            Type = "oneshot";
            User = "root";
            # ntfy, outline-export, and actual-cli need several secrets
            EnvironmentFile = config.sops.secrets.backup.path;
            NoNewPrivileges = true;
            PrivateTmp = true;
          };
        };
      };
    };

    # Hotplug trigger. The script polls and resolves the mount by ID_SERIAL
    # before the udisks2 automount lands.
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="block", ENV{DEVTYPE}=="disk", \
        ENV{ID_SERIAL}=="${backupSerial}", \
        TAG+="systemd", ENV{SYSTEMD_WANTS}+="backup.service"
    '';
  };
}
