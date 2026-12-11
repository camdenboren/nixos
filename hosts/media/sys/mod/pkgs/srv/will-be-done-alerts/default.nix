{
  config,
  inputs,
  pkgs,
  system,
  ...
}:

let
  dataDir = "/var/lib/will-be-done-alerts";
  package = inputs.will-be-done-alerts.packages.${system}.default.override {
    configFile = ./config.capnp;
  };
  # workerd resolves `embed` paths in config.capnp relative to the config
  # file itself (absolute paths are rejected), and the package only installs
  # config.capnp into its output, so stage the CA cert next to it
  runtimeDir = pkgs.runCommand "will-be-done-alerts-runtime" { } ''
    cp -r ${package} $out
    # cp -r preserves the package's read-only 555 mode on $out
    chmod +w $out
    cp ${../../../../../../../common/sys/dot/acme/home-local.pem} $out/home-local.pem
  '';
in
{
  users.users.will-be-done-alerts = {
    isSystemUser = true;
    group = "will-be-done-alerts";
  };
  users.groups.will-be-done-alerts = { };

  systemd.services.will-be-done-alerts = {
    enable = true;
    description = "A Cloudflare Worker that runs daily at a configurable local time, checks that date's will-be-done daily list, and posts to ntfy only when tasks remain unfinished";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    serviceConfig = {
      Restart = "always";
      # workerd's cron scheduler stores its Durable Object state in
      # ./cron-storage relative to the working directory, and workerd does not
      # create that directory itself
      WorkingDirectory = dataDir;
      StateDirectory = "will-be-done-alerts";
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${dataDir}/cron-storage";
      ExecStart = "${pkgs.workerd}/bin/workerd serve --experimental ${runtimeDir}/config.capnp";
      User = "will-be-done-alerts";
      Group = "will-be-done-alerts";
      EnvironmentFile = config.sops.secrets.will-be-done-alerts.path;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      UMask = "0027";
    };
  };
}
