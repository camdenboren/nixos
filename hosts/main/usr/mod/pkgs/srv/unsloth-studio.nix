{
  config,
  pkgs-unstable,
  ...
}:

let
  # runtime managed by unsloth-desktop; created on the desktop's first run.
  # mirrors `unsloth/studio/systemd/unsloth-studio.service.in`
  unslothBin = "${config.home.homeDirectory}/.unsloth/studio/unsloth_studio/bin/unsloth";

  # replicate `unsloth-desktop`'s fhs approach for studio so that it has access
  # to all necessary libraries (which are not yet nixified)
  studioFhsEnv = pkgs-unstable.buildFHSEnv {
    pname = "unsloth-studio-fhs";
    version = "0.0.1";
    includeClosures = true;
    targetPkgs =
      p: with p; [
        webkitgtk_4_1
        gtk3
        libsoup_3
        glib-networking
        gsettings-desktop-schemas
        hicolor-icon-theme
        shared-mime-info
        libayatana-appindicator
        libnghttp2
        nodejs_24
        cacert
        gcc
        pciutils
        vulkan-loader
      ];
    profile = ''
      export SSL_CERT_FILE="${pkgs-unstable.cacert}/etc/ssl/certs/ca-bundle.crt"
    '';
    runScript = "${unslothBin} studio -H 0.0.0.0 -p 8888";
  };
in
{
  # primarily acts as the "base" installation for usage via studio
  home.packages = with pkgs-unstable; [ unsloth-desktop ];

  # serves the OpenAI-compatible Studio API at boot so pi can reach the API
  # without opening the desktop app
  #
  # the firewall admits only media, whose nginx vhosts it at unsloth.home.local;
  # studio's own API key auth is the remaining gate
  systemd.user.services.unsloth-studio = {
    Unit = {
      Description = "Unsloth Studio inference server";
      Documentation = "https://github.com/unslothai/unsloth";
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
      # idle until unsloth-desktop has provisioned the runtime
      ConditionPathExists = unslothBin;
    };
    Service = {
      Type = "simple";
      # bwrap+FHS wrapper; the bare venv binary can't exec on NixOS (stub-ld)
      ExecStart = "${studioFhsEnv}/bin/unsloth-studio-fhs";
      Restart = "on-failure";
      RestartSec = 10;
      # llama-server children get their own cleanup budget
      KillMode = "mixed";
      TimeoutStopSec = 120;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
