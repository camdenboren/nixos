{
  pkgs,
  pkgs-unstable,
  ...
}:

{
  home.packages = with pkgs; [
    package-version-server
  ];
  programs.zed-editor = {
    enable = true;
    package = pkgs-unstable.zed-editor;

    extensions = [
      "nix"
      "harper"
      "java"
      "vue"
      "zed-legacy-themes"
    ];

    mutableUserDebug = false;
    mutableUserKeymaps = false;
    mutableUserSettings = false;
    mutableUserTasks = false;

    userSettings = {
      # basic
      auto_update = false;
      colorize_brackets = true;
      vim_mode = true;
      relative_line_numbers = "enabled";
      soft_wrap = "editor_width";
      autosave = {
        after_delay = {
          milliseconds = 500;
        };
      };
      tabs = {
        git_status = true;
      };
      max_tabs = 10;
      project_panel = {
        sticky_scroll = false;
        dock = "left";
      };
      cli_default_open_behavior = "new_window";

      # disable crap
      collaboration_panel = {
        button = false;
      };
      debugger = {
        button = false;
      };
      git_panel = {
        button = false;
      };
      outline_panel = {
        button = false;
      };
      terminal = {
        button = false;
      };
      edit_predictions = {
        provider = "none";
      };
      search = {
        button = false;
      };
      tab_bar = {
        show_nav_history_buttons = false;
        show_tab_bar_buttons = false;
      };
      title_bar = {
        show_sign_in = false;
      };
      toolbar = {
        breadcrumbs = false;
        quick_actions = false;
      };
      telemetry = {
        diagnostics = false;
        metrics = false;
      };
      vim = {
        use_regex_search = false;
      };

      # language configs
      languages = {
        "Nix" = {
          language_servers = [
            "nixd"
            "!nil"
          ];
        };
        Python = {
          language_servers = [
            "pyright"
            "ruff"
          ];
          tasks = {
            variables = {
              TEST_RUNNER = "unittest";
            };
          };
        };
      };
      lsp = {
        jdtls = {
          initialization_options.settings.java = {
            jdt.ls.androidSupport.enabled = true;
            import.gradle.enabled = true;
          };
        };
        basedpyright = {
          settings = {
            python.analysis = {
              diagnosticMode = "workspace";
            };
          };
        };
      };
    };
  };
}
