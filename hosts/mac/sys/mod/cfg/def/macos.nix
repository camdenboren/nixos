{
  pkgs,
  pkgs-unstable,
  lib,
  ...
}:

let
  # these workflows are created by the `replace-configs` launchd agent in
  # `hosts/mac/usr/mod/pkgs/srv/replace-configs.nix`
  # the first letter of the app is used as the shortcut (i.e., "Bitwarden" ->
  # cmd-alt-b)
  appsNeedingShortcuts = [
    "Bitwarden"
    "ClickUp"
    "Duck"
    "FreeTube"
    "Ghostty"
    "LibreWolf"
    "Mullvad"
    "UTM"
    "Zed"
  ];
  makeShortcutEntry = app: {
    name = "(null) - Launch${app} - runWorkflowAsService";
    value = {
      key_equivalent = "@~${builtins.substring 0 1 (lib.strings.toLower app)}";
      presentation_modes = {
        ContextMenu = 1;
        ServicesMenu = 1;
        TouchBar = 1;
      };
    };
  };
in
{
  # only affects the AC power source–battery is handled manually via a
  # `pmset -b` call in the activation script. additionally, the screenLock
  # delay requires a `sysadminctl` call, so it's relegated to the scripts
  # well
  power.sleep = {
    computer = 30;
    display = 30;
  };

  system = {
    defaults = {
      CustomUserPreferences = {
        "com.apple.finder" = {
          NSUserKeyEquivalents = {
            # use command-option-shift-c to leave command-option-c free for
            # ClickUp–note that the menu item is using curly quotes here
            "Copy “Desktop” as Pathname" = "@~$c";
            # use control-option-d to leave command-option-d free for Duck
            Downloads = "^~d";
            "Hide Sidebar" = "~^s";
            "New Finder Window" = "@$n";
          };
        };

        "com.apple.screensaver" = {
          idleTime = 0;
        };

        "com.apple.symbolichotkeys" = {
          AppleSymbolicHotKeys = {
            # Schema is:
            #
            # «ACTION» =         {
            #   enabled = «IS_ENABLED»;
            #   value = {
            #     parameters = [
            #       «ASCII»
            #       «KEY_CODE»
            #       «MODIFIERS»
            #     ];
            #     type = "standard";
            #   };
            # };
            #
            # With the vars from the following links:
            # ACTION: https://github.com/NUIKit/CGSInternal/blob/master/CGSHotKeys.h
            # KEY_CODE: https://eastmanreference.com/complete-list-of-applescript-key-codes
            # MODIFIERS: https://gist.github.com/stephancasas/74c4621e2492fb875f0f42778d432973

            # use control-shift for screenshots, leaving command-shift-3/4/5
            # available to LibreWolf. Clipboard shortcuts (29/31) are unchanged.
            "28" = {
              enabled = true;
              value = {
                parameters = [
                  51 # 3
                  20 # 3
                  393216 # control-shift
                ];
                type = "standard";
              };
            };

            "30" = {
              enabled = true;
              value = {
                parameters = [
                  52 # 4
                  21 # 4
                  393216 # control-shift
                ];
                type = "standard";
              };
            };

            "184" = {
              enabled = true;
              value = {
                parameters = [
                  53 # 5
                  23 # 5
                  393216 # control-shift
                ];
                type = "standard";
              };
            };

            # disable kCGSHotKeyToggleDockAutohide on command-option-d
            # so Duck can use it
            "52" = {
              enabled = false;
              value = {
                parameters = [
                  100 # d
                  2 # d
                  1572864 # command-option
                ];
                type = "standard";
              };
            };

            # remap kCGSHotKeyDecreaseDisplayBrightness to F1
            "53" = {
              enabled = true;
              value = {
                parameters = [
                  65535 # non-ascii
                  122 # F1
                  8388608 # Fn
                ];
                type = "standard";
              };
            };

            # remap kCGSHotKeyIncreaseDisplayBrightness to F2
            "54" = {
              enabled = true;
              value = {
                parameters = [
                  65535 # non-ascii
                  120 # F2
                  8388608 # Fn
                ];
                type = "standard";
              };
            };

            # disable kCGSHotKeySelectPreviousInputSource on ctrl-spacebar
            # to prevent duplication due to spotlight's remap
            "60" = {
              enabled = false;
              value = {
                parameters = [
                  32 # space
                  49 # spacebar
                  262144 # control
                ];
                type = "standard";
              };
            };

            # remap kCGSHotKeySpotlightSearchField to control-spacebar
            "64" = {
              enabled = true;
              value = {
                parameters = [
                  32 # space
                  49 # spacebar
                  262144 # control
                ];
                type = "standard";
              };
            };

            # remap kCGSHotKeySpotlightWindow to command-option-1
            # idk if this is needed
            "65" = {
              enabled = true;
              value = {
                parameters = [
                  49 # 1
                  18 # 1
                  1572864 # command-option
                ];
                type = "standard";
              };
            };

            # remap kCGSHotKeySpaceLeft to option-command-left
            "79" = {
              enabled = true;
              value = {
                parameters = [
                  65535 # non-ascii
                  123 # left
                  9961472 # option-command-fn
                ];
                type = "standard";
              };
            };

            # remap kCGSHotKeySpaceRight to option-command-right
            "81" = {
              enabled = true;
              value = {
                parameters = [
                  65535 # non-ascii
                  124 # right
                  9961472 # option-command-fn
                ];
                type = "standard";
              };
            };
          };
        };

        "dev.zed.Zed" = {
          NSUserKeyEquivalents = {
            "Save All" = "~^$s";
          };
        };

        NSGlobalDomain = {
          AppleAccentColor = -1;
          AppleHighlightColor = "0.847059 0.847059 0.862745 Graphite";
          "com.apple.sound.uiaudio.enabled" = 0;
          CGDisableCursorLocationMagnification = true;
          NSGlassDiffusionSetting = true;
          NSUserKeyEquivalents = {
            Minimize = "^h";
            "Shut Down" = "@~$d";
          };
          SLSMenuBarUseBlurredAppearance = true;
        };

        pbs.NSServicesStatus = builtins.listToAttrs (map makeShortcutEntry appsNeedingShortcuts);
      };

      dock = {
        tilesize = 54;
        magnification = false;

        orientation = "left";
        mineffect = "genie";
        minimize-to-application = false;

        autohide = true;
        launchanim = true;
        show-process-indicators = true;
        show-recents = false;

        appswitcher-all-displays = true;
        enable-spring-load-actions-on-all-items = true;
        mouse-over-hilite-stack = false;
        mru-spaces = false;

        # set hot corners, where 1 = disabled and 2 = mission control
        wvous-bl-corner = 1;
        wvous-br-corner = 1;
        wvous-tl-corner = 2;
        wvous-tr-corner = 1;

        persistent-apps = [
          "${pkgs.librewolf}/Applications/LibreWolf.app"
          "${pkgs-unstable.zed-editor}/Applications/Zed.app"
          "${pkgs.ghostty-bin}/Applications/Ghostty.app"
          "${pkgs.bitwarden-desktop}/Applications/Bitwarden.app"
          "${pkgs.freetube}/Applications/FreeTube.app"
          "/Applications/ClickUp.app"
          "/Applications/zoom.us.app"
          "${pkgs.utm}/Applications/UTM.app"
        ];
      };

      finder = {
        AppleShowAllExtensions = true;
        AppleShowAllFiles = true;
        FXDefaultSearchScope = "SCcf";
        FXPreferredViewStyle = "NIsv";
        _FXShowPosixPathInTitle = true;
        QuitMenuItem = true;
        ShowExternalHardDrivesOnDesktop = false;
      };

      LaunchServices.LSQuarantine = false;

      loginwindow = {
        GuestEnabled = false;
        SHOWFULLNAME = false;
      };

      menuExtraClock = {
        ShowAMPM = false;
        ShowDate = 2;
        ShowDayOfWeek = false;
      };

      NSGlobalDomain = {
        AppleInterfaceStyle = "Dark";
        AppleIconAppearanceTheme = "TintedDark";
        AppleShowScrollBars = "WhenScrolling";
        "com.apple.mouse.tapBehavior" = 1;
        "com.apple.trackpad.scaling" = 2.5;
        "com.apple.swipescrolldirection" = false;
        "com.apple.trackpad.enableSecondaryClick" = true;
        NSDisableAutomaticTermination = false;
        NSScrollAnimationEnabled = true;
      };

      screencapture.location = "~/Downloads/Images";

      spaces.spans-displays = true;

      trackpad = {
        FirstClickThreshold = 1;
        SecondClickThreshold = 1;
        Clicking = true;
      };

      WindowManager.EnableStandardClickToShowDesktop = false;
    };

    # keyboard remappings
    keyboard = {
      enableKeyMapping = true;
      remapCapsLockToEscape = true;
    };

    startup.chime = false;
  };
}
