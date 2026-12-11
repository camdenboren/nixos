{
  config,
  lib,
  hostname,
  ...
}:

let
  isVM = lib.hasSuffix "vm" hostname;
in
{
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      gtk-theme = "adw-gtk3-dark";
      icon-theme = "Dracula";
      clock-format = "12h";
      clock-show-seconds = false;
      clock-show-weekday = false;
      clock-show-date = false;
      color-scheme = "prefer-dark";
      text-scaling-factor = if (lib.hasPrefix "main" hostname) then 1.15 else 1.25;
    };
    "org/gnome/desktop/notifications" = {
      show-in-lock-screen = false;
    };
    "org/gnome/desktop/sound" = {
      event-sounds = false;
    };
    "org/gnome/desktop/search-providers" = {
      disabled = [
        "org.gnome.Epiphany.desktop"
        "org.gnome.seahorse.Application.desktop"
        "org.gnome.clocks.desktop"
        "org.gnome.Characters.desktop"
        "org.gnome.Calendar.desktop"
        "org.gnome.Calculator.desktop"
        "org.gnome.Contacts.desktop"
      ];
    };
    "org/gnome/desktop/wm/preferences" = {
      button-layout = "appmenu:close";
      focus-mode = "sloppy";
      num-workspaces = 4;
    };
    "org/gnome/mutter" = {
      dynamic-workspaces = false;
      workspaces-only-on-primary = false;
    };
    "org/gnome/desktop/peripherals/mouse" = {
      natural-scroll = hostname == "macvm";
      speed =
        if (hostname == "media") then
          0.0
        else if (hostname == "macvm") then
          0.85
        else
          1.0;
    };
    "org/gnome/desktop/screensaver" = {
      lock-enabled = true;
    };
    "org/gnome/shell" = {
      always-show-log-out = true;
      favorite-apps = [
        "org.gnome.Nautilus.desktop"
        "librewolf.desktop"
        "dev.zed.Zed.desktop"
        "com.mitchellh.ghostty.desktop"
        "notes.desktop"
      ]
      ++ lib.optionals (!isVM) [
        "bitwarden.desktop"
        "freetube.desktop"
        "org.gnome.Lollypop.desktop"
        "com.github.wwmm.easyeffects.desktop"
      ]
      ++ lib.optionals (hostname == "main") [
        "cockos-reaper.desktop"
      ]
      ++ lib.optionals (hostname == "media") [
        "media.desktop"
      ]
      ++ lib.optionals (!isVM) [
        "steam.desktop"
      ];
      enabled-extensions = [
        "gnome-one-window-wonderland@jqno.nl"
        "blur-my-shell@aunetx"
        "just-perfection-desktop@just-perfection"
        "focus-changer@heartmire"
        "date-menu-formatter@marcinjakubowski.github.com"
      ]
      ++ lib.optionals (hostname == "media") [
        "auto-move-windows@gnome-shell-extensions.gcampax.github.com"
      ];
    };
    "org/gnome/shell/extensions/blur-my-shell" = {
      hacks-level = 2;
      sigma = 0;
    };
    "org/gnome/shell/extensions/blur-my-shell/applications" = {
      blur = true;
      sigma = 0;
      brightness = 0.60;
      customize = false;
      dynamic-opacity = false;
      opacity = 230;
      whitelist = [
        "dev.zed.Zed"
        "com.mitchellh.ghostty"
      ];
    };
    "org/gnome/shell/extensions/blur-my-shell/appfolder" = {
      blur = false;
    };
    "org/gnome/shell/extensions/blur-my-shell/lockscreen" = {
      blur = false;
    };
    # Readjust displays if not working on multi-monitor
    "org/gnome/shell/extensions/blur-my-shell/overview" = {
      blur = true;
      customize = true;
      sigma = 30;
      style-components = 3;
    };
    "org/gnome/shell/extensions/blur-my-shell/panel" = {
      blur = true;
      override-background-dynamically = true;
    };
    "org/gnome/shell/extensions/blur-my-shell/screenshot" = {
      blur = false;
    };
    "org/gnome/shell/extensions/blur-my-shell/window-list" = {
      blur = false;
    };
    "org/gnome/shell/extensions/one-window-wonderland" = {
      ignore-list = lib.mkIf (hostname == "main") "REAPER, Zed";
      gap-size = 0;
    };
    "org/gnome/shell/extensions/just-perfection" = {
      # visibility
      accessibility-menu = false;
      dash-separator = false;
      world-clock = false;
      weather = false;
      events-button = false;
      support-notifier-type = 0;
      workspace-popup = false;
      workspace = false;
      window-preview-caption = false;

      # icons
      window-picker-icon = false;
      power-icon = false;

      # customize
      panel-button-padding-size = 1;
      panel-indicator-padding-size = 1;
    };
    "org/gnome/shell/extensions/auto-move-windows" = {
      application-list = [
        "com.github.wwmm.easyeffects.desktop:4"
      ];
    };
    "org/gnome/shell/extensions/date-menu-formatter" = {
      font-size = 11;
      formatter = "01_luxon";
      pattern = "h:mm";
    };
    "org/gnome/Lollypop" = {
      show-sidebar-labels = false;
      # open playlists on startup
      startup-id = -16;
      # show `All tracks` in playlists
      shown-playlists = [
        (-2)
        (-99)
      ];
      shown-album-lists = [
        (-8) # no idea
        (-11) # artists
        (-16) # playlists
        (-99) # albums
        (-101) # playing albums
        (-103) # search
        (-104) # lyrics
      ];

    };
    "org/gnome/nautilus/preferences" = {
      show-delete-permanently = true;
    };
    "org/gnome/settings-daemon/plugins/power" = {
      power-button-action = "interactive";
      sleep-inactive-ac-type = "nothing";
    };
    "org/gnome/desktop/session" = {
      idle-delay = lib.hm.gvariant.mkUint32 1800;
    };
  };

  # gtk styling
  gtk = {
    enable = true;
    theme.name = "adw-gtk3-dark";
    iconTheme.name = "Dracula";
    gtk4.theme = config.gtk.theme;
  };

  # qt styling
  qt = {
    enable = true;
    platformTheme.name = "adwaita";
    style.name = "adwaita-dark";
  };
}
