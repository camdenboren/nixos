{
  config,
  pkgs,
  ...
}:

let
  # the saved profile the unit serves, created once, after the first
  # `strata launch` setup has written its run config
  profile = "launch-qwen4";
  profilePath = "${config.home.homeDirectory}/.config/strata/profiles/${profile}.json";

  strataBin = "${pkgs.strata-cli}/bin/strata";
in
{
  # serves the OpenAI-compatible API at boot so pi can reach it without a
  # terminal session; the firewall admits only media, whose nginx vhosts it at
  # strata.home.local; whatever API key the run config carries (if setup
  # generated one) is the remaining gate
  systemd.user.services.strata = {
    Unit = {
      Description = "Strata inference server";
      Documentation = "https://github.com/Niko1221/Strata";
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
      # idle until the one-time profile setup above has run
      ConditionPathExists = profilePath;
    };
    Service = {
      Type = "simple";
      ExecStart = "${strataBin} serve --profile ${profile} --host 0.0.0.0 --port 8060";
      Restart = "on-failure";
      RestartSec = 10;
      # the engine child gets its own cleanup budget
      KillMode = "mixed";
      TimeoutStopSec = 120;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
