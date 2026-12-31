{
  pkgs,
  pkgs-unstable,
  lib,
  config,
  system,
  hostname,
  ...
}:

let
  jsonFormat = pkgs.formats.json { };
  network.api_url = "https://llm.home.local";
  network.api_url2 = "https://unsloth.home.local";
  network.api_url3 = "https://strata.home.local";
  isVM = lib.hasSuffix "vm" hostname;
  isWork = lib.hasPrefix "mac" hostname;
  isDarwin = lib.hasSuffix "-darwin" system;
  mcp = import ../../../../dot/agents/mcp.nix { inherit pkgs; };

  # inject the url + api key into the strata-cli env so that things like
  # `strata monitor` work as intended
  strataCli = pkgs.symlinkJoin {
    name = "strata-cli-monitor";
    paths = [ pkgs.strata-cli ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/strata"
      makeWrapper ${pkgs.strata-cli}/bin/strata "$out/bin/strata" \
        --run 'export STRATA_URL="${network.api_url3}"' \
        --run '[ -r /run/secrets/llm-strata ] && export STRATA_API_KEY="$(cat /run/secrets/llm-strata)" || true'
    '';
  };

  rtkEnv = {
    RTK_TELEMETRY_DISABLED = "true";
    RTK_DB_PATH = "${config.home.homeDirectory}/rtk/history.db";
  };

  # link local extensions s.t. they show up as plain `name` in pi
  mkExtension =
    name:
    let
      src = ../../../../dot/agents/extensions/${name};
      entry = "${src}/index.ts";
    in
    assert lib.assertMsg (builtins.pathExists entry) "mkExtension ${name}: missing ${entry}";
    "${
      pkgs.linkFarm name [
        {
          inherit name;
          path = src;
        }
      ]
    }/${name}/index.ts";

  allowPaths = [
    "."
    "/tmp"
    "~/rtk"
    "${config.xdg.cacheHome}/nix"
  ];

  allowReadPaths = [
    ".agents/skills"
    "~/.config/git/config"
    "/nix/store"
    "~/.nix-profile"
    "/nix/var/nix/daemon-socket"
    "/nix/var/nix/profiles"
    "/etc/nix"
    "~/Documents/Repos/Reference"
    "${config.xdg.configHome}/nix"
    "${config.xdg.stateHome}/nix"
    "${config.xdg.cacheHome}/nix"
  ];

  denyPaths = [
    "~/.ssh"
    "~/.config"
    "~/.local"
    "/var/lib"
    "/etc/ssh"
    "~/.bash_history"
  ]
  # no reason to directly access this since it's just media and personal data
  ++ lib.optionals (hostname == "media") [
    "/mnt/media"
    "/run/camdenboren/media/backup"
  ]
  ++ lib.optionals isDarwin [
    "/Library"
    "~/Library"
  ];

  sandbox = {
    enabled = true;

    network = {
      disabled = false;
      allowedDomains = [
        "archive.home.local"
      ]
      ++ lib.optionals isVM [
        "127.0.0.1"
        "github.com"
        "*.github.io"
        "pypi.org"
        "crates.io"
        "index.crates.io"
        "static.crates.io"
        "registry.npmjs.org"
        "files.pythonhosted.org"
      ];
      allowUnixSockets = [ "/nix/var/nix/daemon-socket/socket" ];
      # above is insufficient for linux hosts
      allowAllUnixSockets = !isDarwin;
    };

    filesystem = {
      allowRead = allowPaths ++ allowReadPaths;
      denyRead = denyPaths;
      allowWrite = allowPaths;
      denyWrite = denyPaths;
    };
  };

  pi-permissions = {
    permission = {
      "*" = "allow";

      bash = {
        "*" = "allow";
        # i want this, but it confuses the heck out of qwen
        #"rm *" = "deny";
        "ssh *" = "deny";
        "gam *" = "deny";
        "sudo *" = "deny";
        "sops *" = "deny";
        "rsync *" = "deny";
        "history" = "deny";
        "history *" = "deny";
        "fd * /nix/store *" = "deny";
        "fd * /nix/store/ *" = "deny";
        "find /nix/store *" = "deny";
        "find /nix/store/ *" = "deny";
        "find * /nix/store *" = "deny";
        "find * /nix/store/ *" = "deny";
        "gh *" = "ask";
        "git *" = "ask";
        "git add" = "allow";
        "git add *" = "allow";
        "git status" = "allow";
        "git status *" = "allow";
        "git diff" = "allow";
        "git diff *" = "allow";
        "git log" = "allow";
        "git log *" = "allow";
        "git show" = "allow";
        "git show *" = "allow";
        "git branch" = "allow";
        "git branch *" = "allow";
        "git ls-files" = "allow";
        "git ls-files *" = "allow";
        "git rev-parse *" = "allow";
      };

      path = {
        "*.env" = "deny";
        "*.env.*" = "deny";
        "*.pem" = "deny";
        "*.key" = "deny";
        "*.p8" = "deny";
        "*.p12" = "deny";
        "*.pfx" = "deny";
        "*.jks" = "deny";
        "*.keystore" = "deny";
        "*credentials*" = "deny";
        "*secret*" = "deny";
        "*auth*.json" = "deny";
        "*token*" = "ask";
        "*ssh_host_*_key" = "deny";
        "*id_rsa*" = "deny";
        "*id_ed25519*" = "deny";
        "*id_ecdsa*" = "deny";
        "*service-account*" = "deny";
      };

      special = {
        doom_loop = "deny";
      };
    };
  };
in
{
  home = {
    sessionVariables = rtkEnv;

    # needed for pi + pi-sandbox
    packages =
      with pkgs;
      [
        ripgrep
        rtk
      ]
      ++ lib.optionals (!isDarwin) [
        bubblewrap
        socat
        wl-clipboard # pi
      ]
      ++ lib.optionals (hostname == "main") [
        strataCli
      ];

    file = {
      # creates alternate rtk dir so i don't have to manually migrate it after
      # first run; RTK_DB_PATH may not populate in shell until restarting,
      # though acp usage should work immediately
      "rtk/.init".text = "";

      # needed for pi packages + custom pi review; latter based on:
      # `opencode/packages/core/src/plugin/command/review.txt`
      ".pi/agent/prompts".source = ../../../../dot/agents/prompts;
      ".pi/agent/sandbox.json".source = jsonFormat.generate "sandbox" sandbox;
      ".pi/agent/extensions/pi-permission-system/config.json".source =
        jsonFormat.generate "pi-permissions" pi-permissions;

      # skills
      ".agents/skills".source = ../../../../dot/agents/skills;

      # mcp
      ".agents/mcp.json".source = jsonFormat.generate "mcp" mcp;
      ".pi/agent/mcp.json".source = jsonFormat.generate "mcp" mcp;
    };
  };

  programs = {
    pi-coding-agent = {
      enable = true;
      # darwin's node process doesn't trust the self-signed cert in the system
      # keychain; to avoid this wrapper, we'll need to figure out a way to get
      # the self-signed cert into darwin's PEM bundle (like we do w/ linux)
      package =
        if isDarwin then
          pkgs.symlinkJoin {
            name = "pi-coding-agent-with-local-ca";
            paths = [ pkgs-unstable.pi-coding-agent ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              rm "$out/bin/pi"
              makeWrapper ${pkgs-unstable.pi-coding-agent}/bin/pi "$out/bin/pi" \
                --set NODE_EXTRA_CA_CERTS ${../../../../../sys/dot/acme/home-local.pem}
            '';
          }
        else
          pkgs-unstable.pi-coding-agent;

      context =
        lib.optionalString (!isVM) ''
          You’re running in a sandboxed environment with no access to external
          networks (only archive.home.local is allowed) and limited filesystem
          access—read/write is restricted to the current directory, a few repos,
          and /tmp (nix-related directories are largely read-only). Avoid
          operations like cloning repos from GitHub, installing packages from
          npm, or reading network resources; if you need to fetch content,
          suggest manual alternatives instead. Additionally, some command
          sanitation is also applied to preserve tokens.
        ''
        + lib.optionalString isVM ''
          You’re running in a sandboxed environment with minimal access to
          internal and external networks (only loopback + archive.home.local are
          allowed internally, though things like GitHub and popular package
          registries are also allowed externally) and limited filesystem
          access—read/write is restricted to the current directory, a few repos,
          and /tmp (nix-related directories are largely read-only). Feel free to
          leverage operations like cloning repos from GitHub, installing
          packages from npm, or reading permitted network resources.
          Additionally, some command sanitation is also applied to preserve
          tokens.
        ''
        + ''

          ~/Documents/Repos/Reference/<name> symlinks directly to the current
          /nix/store source tree of each upstream project pinned by this config
          (e.g., nixpkgs, home-manager, jellyfin, zed, etc.).
          ~/Documents/Repos/Reference/metadata holds recent GitHub issue/PR
          metadata (JSON) for nixpkgs, nix-darwin, and home-manager. Read these
          in place instead of cloning or fetching upstream code — the symlinks
          refresh on every system rebuild.

          Default to pi-lsp for checking most file edits since targeted LSP
          diagnostics/fixes on a few edited files would be faster than a
          full-project lint/typecheck — e.g., for exact-range diagnostics or a
          source action like source.fixAll/source.organizeImports. As needed, run
          the repo's authoritative lint/typecheck/build/test commands before
          considering a task done; pi-lsp is a fast intermediate signal, not a
          replacement for CI.
        '';

      settings = {
        defaultModel =
          if isWork then
            "gpt-6.2-sol"
          else if isVM then
            "deepseek-v4.1-flash"
          else
            "qwen4-35b-a3b-ud-iq4_xs";
        defaultProvider =
          if isWork then
            "openai"
          else if isVM then
            "opencode-go"
          else
            "strata";
        defaultThinkingLevel = "medium";
        packages = [
          "${pkgs.pi-lsp}/lib/pi-lsp"
          "${pkgs.rtk.src}/hooks/pi/rtk.ts"
          "${pkgs.pi-sandbox}/lib/pi-sandbox/index.ts"
          "${pkgs.pi-permission-system}/lib/pi-permission-system/index.ts"
          "${mkExtension "nix-find"}"
        ];
      };

      models = lib.mkIf (!isWork && !isVM) {
        providers = {
          strata = {
            api = "openai-completions";
            apiKey = "!cat /run/secrets/llm-strata";
            baseUrl = "${network.api_url3}/v1";
            models = [
              {
                # IQ4_XS hits >150 t/s @ 128k context
                id = "qwen4-35b-a3b-ud-iq4_xs";
                name = "Qwen4";
                reasoning = true;
              }
            ];
          };
          unsloth = {
            api = "openai-completions";
            apiKey = "!cat /run/secrets/llm-unsloth";
            baseUrl = "${network.api_url2}/v1";
            models = [
              {
                # IQ4_XS hits >50 t/s @ 128k context
                id = "unsloth/Qwen4-35B-A3B-GGUF:UD-IQ4_XS";
                name = "Qwen4";
                reasoning = true;
              }
            ];
          };
          ollama = {
            api = "openai-completions";
            apiKey = "ollama";
            baseUrl = "${network.api_url}/v1";
            headers.Authorization = "!cat /run/secrets/llm-basic";
            models = [
              {
                id = "qwen4:latest";
                reasoning = true;
              }
              {
                id = "gpt-oss:latest";
                reasoning = true;
              }
            ];
          };
        };
      };
    };

    zed-editor.userSettings = {
      agent = {
        enabled = true;
        button = false;
        dock = "right";
        notify_when_agent_waiting = "all_screens";
        threads_sidebar.position = "right";
      };

      agent_servers = {
        Pi = {
          type = "custom";
          command = "${pkgs.pi-acp}/bin/pi-acp";
          env = rtkEnv;
        };
      };
    };
  };
}
