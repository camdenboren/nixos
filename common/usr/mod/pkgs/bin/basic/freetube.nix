{
  config,
  lib,
  pkgs,
  system,
  hostname,
  ...
}:

let
  isDarwin = lib.hasSuffix "-darwin" system;
  darwinConfigDir = "${config.home.homeDirectory}/Library/Application Support/FreeTube";
in
{
  # keep hm's generated settings, but corect the location on macOS
  xdg.configFile."FreeTube/hm_settings.db" = lib.mkIf (isDarwin && config.programs.freetube.enable) {
    target = "${darwinConfigDir}/hm_settings.db";
    onChange = lib.mkForce ''
      run ${pkgs.coreutils}/bin/install -m644 $VERBOSE_ARG ${
        lib.escapeShellArgs [
          "${darwinConfigDir}/hm_settings.db"
          "${darwinConfigDir}/settings.db"
        ]
      }
    '';
  };

  programs.freetube = {
    enable = true;

    settings = {
      bounds = {
        x = if isDarwin then 136 else 925;
        y = if isDarwin then 254 else 346;
        width = if isDarwin then 2288 else 723;
        height = if isDarwin then 1262 else 802;
        maximized = true;
        fullScreen = false;
      };
      checkForUpdates = false;
      checkForBlogPosts = false;
      hideHeaderLogo = true;
      mainColor = if (hostname == "media") then "Teal" else "Red";
      secColor = if (hostname == "media") then "CatppuccinFrappeTeal" else "Red";
      autoplayVideos = true;
      defaultQuality = if (hostname == "main") then "1440" else "1080";
      fetchSubscriptionsAutomatically = false;
      saveWatchedProgress = false;
      rememberHistory = false;
      useSponsorBlock = true;
      sponsorBlockShowSkippedToast = false;
      sponsorBlockSelfPromo = {
        color = "Yellow";
        skip = "autoSkip";
      };
      sponsorBlockInteraction = {
        color = "Green";
        skip = "doNothing";
      };
      uiScale = 110;
      defaultViewingMode = "theatre";
      displayVideoPlayButton = false;
      externalPlayer = "mpv";
      rememberSearchHistory = false;
      baseTheme = "black";
      hideLabelsSideBar = true;
      hideActiveSubscriptions = true;
      enableSubtitlesByDefault = true;
    }
    // lib.optionalAttrs isDarwin {
      externalPlayerExecutable = "/Users/camdenboren/.nix-profile/bin/mpv";
    };
  };
}
