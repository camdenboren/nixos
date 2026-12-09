{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.will-be-done;

  inherit (lib)
    attrsToList
    literalExpression
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  # The app's config schema expects "true"/"false" strings for booleans,
  # so serialize bools explicitly rather than letting systemd write 1/0.
  envValue = v: if builtins.isBool v then (if v then "true" else "false") else toString v;

  # systemd's StateDirectory takes a name relative to /var/lib, so a
  # configurable stateDir is only supportable as a single directory
  # directly under /var/lib (enforced by the assertion below).
  stateDirName = lib.removePrefix "/var/lib/" cfg.stateDir;

  envVars = [
    {
      name = "PORT";
      value = toString cfg.port;
    }
    {
      name = "WBD_STORAGE_PATH";
      value = cfg.stateDir;
    }
  ]
  ++ map (e: {
    inherit (e) name;
    value = envValue e.value;
  }) (attrsToList cfg.environment);
in
{
  options.services.will-be-done = {
    enable = mkEnableOption "the will-be-done self-hosted task manager server";

    package = lib.mkPackageOption pkgs "will-be-done" { };

    port = mkOption {
      type = types.port;
      default = 3000;
      description = ''
        Port the will-be-done server listens on.

        Note: the upstream server currently binds to 0.0.0.0 unconditionally,
        so this port is reachable on every interface regardless of nginx;
        keep it firewalled off from untrusted networks if you only want
        nginx to serve it.
      '';
    };

    user = mkOption {
      type = types.str;
      default = "will-be-done";
      description = "System user under which the server runs.";
    };

    group = mkOption {
      type = types.str;
      default = "will-be-done";
      description = "Group under which the server runs.";
    };

    stateDir = mkOption {
      type = types.str;
      default = "/var/lib/will-be-done";
      description = ''
        Directory where the SQLite database and uploaded attachments are
        stored (WBD_STORAGE_PATH). Must be a single directory directly
        under /var/lib (e.g. /var/lib/will-be-done), because systemd's
        StateDirectory entries cannot contain subdirectories.
      '';
    };

    environment = mkOption {
      type = types.attrsOf (
        types.oneOf [
          types.str
          types.int
          types.bool
        ]
      );
      default = { };
      description = ''
        Extra environment variables for the server, e.g. the optional
        Google Sign-In or Resend email integration:

        {
          WBD_GOOGLE_CLIENT_ID = "...";
          WBD_GOOGLE_CLIENT_SECRET = "...";
          WBD_EMAIL_RESEND_API_KEY = "...";
          WBD_EMAIL_FROM = "tasks@example.com";
        }

        See apps/api/src/env.ts in the upstream repo for the full list.
        Secrets should go in <option>services.will-be-done.environmentFile</option>
        instead of being stored in the Nix store.
      '';
      example = literalExpression ''
        {
          WBD_GOOGLE_CLIENT_ID = "…";
          WBD_RATE_LIMIT_ENABLED = true;
        }
      '';
    };

    environmentFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = ''
        Path to a file with additional environment variables in
        KEY=value form (see systemd.exec "EnvironmentFile"). Use it for
        secrets so they don't end up in the Nix store.
      '';
    };

    openFirewall = mkEnableOption "opening the will-be-done port in the firewall";

    nginx = {
      enable = mkEnableOption "an nginx virtual host reverse-proxying to will-be-done";

      serverName = mkOption {
        type = types.str;
        default = "will-be-done.${config.networking.domain}";
        defaultText = literalExpression ''"will-be-done.<domain>"'';
        description = ''
          server_name of the generated nginx virtual host. Set
          networking.domain, or override this with your own hostname
          (e.g. "tasks.example.lan").
        '';
      };

      forceSSL = mkEnableOption "redirecting HTTP to HTTPS with ACME (Let's Encrypt) certificates";

      virtualHost = mkOption {
        type = types.submodule (
          import "${pkgs.path}/nixos/modules/services/web-servers/nginx/vhost-options.nix" {
            inherit config lib;
          }
        );
        default = { };
        example = literalExpression ''
          {
            serverAliases = [ "tasks.${config.networking.domain}" ];
            listen = [
              { addr = "0.0.0.0"; port = 443; ssl = true; }
            ];
          }
        '';
        description = ''
          Extra configuration for the generated nginx virtual host, using
          the full set of services.nginx.virtualHosts options. Values are
          applied with lib.mkDefault, so anything set here can be
          overridden by other modules; the reverse-proxy location
          (/ -> will-be-done) and forceSSL wiring win over this option.
        '';
      };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion =
          lib.hasPrefix "/var/lib/" cfg.stateDir && stateDirName != "" && !lib.hasInfix "/" stateDirName;
        message = "services.will-be-done.stateDir must be a single directory directly under /var/lib/ (e.g. /var/lib/will-be-done), because systemd StateDirectory entries cannot contain subdirectories.";
      }
    ];

    # Enable nginx automatically when the vhost is requested, but let the
    # user opt out by setting services.nginx.enable = false explicitly.
    services.nginx.enable = mkIf cfg.nginx.enable (lib.mkDefault true);

    users.users.${cfg.user} = {
      description = "will-be-done service account";
      isSystemUser = true;
      inherit (cfg) group;
    };

    users.groups.${cfg.group} = { };

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.will-be-done = {
      description = "Self-hosted will-be-done task manager server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      serviceConfig = {
        User = cfg.user;
        Group = cfg.group;

        # Creates ${cfg.stateDir} owned by the service user and keeps it
        # writable even with ProtectSystem=strict.
        StateDirectory = stateDirName;
        ReadWritePaths = cfg.stateDir;

        ExecStart = lib.getExe cfg.package;
        Environment = map (e: "${e.name}=${e.value}") envVars;
        EnvironmentFile = cfg.environmentFile;

        Restart = "on-failure";
        RestartSec = "5s";

        # Hardening
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        PrivateUsers = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectProc = "invisible";
        ProcSubset = "pid";
        RestrictSUIDSGID = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        LockPersonality = true;
        CapabilityBoundingSet = "";
        SystemCallArchitectures = "native";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
          # interface enumeration (os.networkInterfaces() during fastify's
          # startup address logging) goes through netlink sockets
          "AF_NETLINK"
        ];
        # Deliberately omitted:
        # - MemoryDenyWriteExecute: Bun's JIT allocates writable+executable
        #   memory, which crashes the process (same reason as actual.nix's
        #   V8 comment).
        # - SystemCallFilter: untested against Bun's syscall usage; a missing
        #   syscall means SIGSYS at runtime, which is hard to diagnose.
        UMask = "0077";
        StateDirectoryMode = "0700";
      };
    };

    services.nginx.virtualHosts.${cfg.nginx.serverName} = mkIf cfg.nginx.enable (
      lib.mkMerge [
        # User-supplied vhost options; everything defaults so it can be
        # overridden elsewhere or extended without fighting the proxy setup.
        (lib.mapAttrsRecursive (_: lib.mkDefault) cfg.nginx.virtualHost)
        {
          forceSSL = cfg.nginx.forceSSL;
          enableACME = cfg.nginx.forceSSL;

          locations."/" = {
            proxyPass = "http://127.0.0.1:${toString cfg.port}";
            # The app syncs clients over WebSockets.
            proxyWebsockets = true;
          };

          # The API accepts attachment uploads up to ~96 MiB.
          extraConfig = "client_max_body_size 100m;";
        }
      ]
    );
  };
}
