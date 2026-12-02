{
  pkgs,
  ...
}:

{
  imports = [ ./tasks.nix ];

  services.jellyfin = {
    enable = true;
  };

  homelab = {
    jellyfin.tasks = {
      # runs 5m after `epg-guide`, which is generally plenty of time
      refresh-guide = {
        id = "Jellyfin.LiveTv.Guide.RefreshGuideScheduledTask";
        time = "11:05am";
      };
    };

    backup.scripts.jellyfin = ''
      cd /var/lib/jellyfin/data/backups/
      cp -f \
        "$(${pkgs.coreutils}/bin/ls -AFt \
          | ${pkgs.gnugrep}/bin/grep -v '/$' \
          | ${pkgs.coreutils}/bin/head -1)" \
        "$SERVICES_PATH/jellyfin.zip"
    '';
  };
}
