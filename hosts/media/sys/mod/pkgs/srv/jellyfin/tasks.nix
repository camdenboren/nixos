{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab.jellyfin;

  scheduledTasksDir = "${config.services.jellyfin.configDir}/ScheduledTasks";

  # Jellyfin task IDs are the GUID form of MD5(UTF-16LE type name).
  scheduledTaskId =
    name:
    lib.removeSuffix "\n" (
      builtins.readFile (
        pkgs.runCommand "jellyfin-task-id"
          {
            nativeBuildInputs = [
              pkgs.coreutils
              pkgs.gawk
              pkgs.iconv
            ];
          }
          ''
            hash=$(printf '%s' ${lib.escapeShellArg name} \
              | iconv -f UTF-8 -t UTF-16LE \
              | md5sum \
              | cut -d' ' -f1)
            gawk -v h="$hash" 'BEGIN {
              printf "%s-%s-%s-%s-%s\n",
                substr(h, 7, 2) substr(h, 5, 2) substr(h, 3, 2) substr(h, 1, 2),
                substr(h, 11, 2) substr(h, 9, 2),
                substr(h, 15, 2) substr(h, 13, 2),
                substr(h, 17, 4),
                substr(h, 21, 12)
            }' > "$out"
          ''
      )
    );

  # "11:05", "11:05pm", etc. -> .NET ticks since midnight.
  timeOfDayTicks =
    time:
    let
      match = builtins.match "([0-9]{1,2}):([0-9]{2}) ?(am|pm)?" (lib.toLower (lib.trim time));
      hour = lib.toIntBase10 (builtins.elemAt match 0);
      minute = lib.toIntBase10 (builtins.elemAt match 1);
      suffix = builtins.elemAt match 2;
      hour24 =
        if suffix == "pm" && hour < 12 then
          hour + 12
        else if suffix == "am" && hour == 12 then
          0
        else
          hour;
    in
    (hour24 * 3600 + minute * 60) * 10000000;

  taskTrigger =
    task:
    pkgs.writeText "jellyfin-scheduled-task.json" ''
      [{"Type":"DailyTrigger","TimeOfDayTicks":${toString (timeOfDayTicks task.time)}}]
    '';
in
{
  options.homelab.jellyfin.tasks = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          id = lib.mkOption {
            type = lib.types.str;
            description = "Jellyfin scheduled task type name.";
            example = "Jellyfin.LiveTv.Guide.RefreshGuideScheduledTask";
          };
          time = lib.mkOption {
            type = lib.types.str;
            description = "Daily trigger time, e.g. `11:05am`.";
          };
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Whether to install this task trigger.";
          };
        };
      }
    );
    default = { };
    example = {
      refresh-guide = {
        id = "Jellyfin.LiveTv.Guide.RefreshGuideScheduledTask";
        time = "11:05am";
      };
    };
    description = "Jellyfin scheduled task triggers, keyed by a local name.";
  };

  config = {
    systemd.services.jellyfin.preStart =
      let
        tasks = lib.filterAttrs (_: task: task.enable) cfg.tasks;
      in
      lib.concatStringsSep "\n" (
        [
          "${pkgs.coreutils}/bin/install -d -m 0700 ${lib.escapeShellArg scheduledTasksDir}"
        ]
        ++ lib.mapAttrsToList (
          _: task:
          "${pkgs.coreutils}/bin/install -m 0600 ${taskTrigger task} ${lib.escapeShellArg "${scheduledTasksDir}/${scheduledTaskId task.id}.js"}"
        ) tasks
      );
  };
}
