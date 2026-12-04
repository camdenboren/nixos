_:

{
  services.immich = {
    enable = true;
    host = "127.0.0.1";
    mediaLocation = "/mnt/media/Pictures";
    machine-learning.environment.ORT_DISABLE_TELEMETRY = "1";
  };

  users.users.immich = {
    home = "/mnt/media/Pictures";
    createHome = true;
  };

  homelab.backup.scripts.immich = ''
    pg_dump_local immich
  '';
}
