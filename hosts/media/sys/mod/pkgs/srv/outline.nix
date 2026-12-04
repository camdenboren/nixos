{
  pkgs,
  config,
  ...
}:

let
  baseDomain = "home.local";
  dexURL = "https://dex.${baseDomain}";
  outlineURL = "https://notes.${baseDomain}";
in
{
  services = {
    outline = {
      enable = true;
      forceHttps = false;
      publicUrl = outlineURL;
      storage.storageType = "local";
      oidcAuthentication = {
        authUrl = "${dexURL}/auth";
        tokenUrl = "${dexURL}/token";
        userinfoUrl = "${dexURL}/userinfo";
        clientId = "outline";
        clientSecretFile = (builtins.elemAt config.services.dex.settings.staticClients 0).secretFile;
        scopes = [
          "openid"
          "email"
          "profile"
          "offline_access"
        ];
        usernameClaim = "preferred_username";
        displayName = "Dex";
      };
    };

    dex = {
      enable = true;

      settings = {
        issuer = dexURL;
        # persists refresh_tokens on disk to prevent
        # logging users out during daily server
        # shutdowns
        #
        # also requires setting up postgres via the
        # below service entry; originally went with
        # sqlite, but seemed to run into errors
        # potentially re. concurrent connections
        storage = {
          type = "postgres";
          config.host = "/var/run/postgresql";
        };
        web.http = "127.0.0.1:5556";
        enablePasswordDB = true;
        staticClients = [
          {
            id = "outline";
            name = "Outline Client";
            redirectURIs = [ "${outlineURL}/auth/oidc.callback" ];
            secretFile = config.sops.secrets.dex.path;
          }
        ];
        staticPasswords = [
          {
            email = "9UtEfABpSSrV3g.code@mailbox.org";
            # requires $(shell apacheHttpd)
            # bcrypt hash of the password: $(echo password | htpasswd -BinC 10 admin | cut -d: -f2)
            hashFromEnv = "DEX_PASSWORD_HASH";
            username = "admin";
            # easily generated with `$ uuidgen`
            userID = "6D196B03-8A28-4D6E-B849-9298168CBA34";
          }
        ];
      };
    };

    # create the database for dex to enable persisting
    # `refresh_token`
    postgresql = {
      ensureDatabases = [ "dex" ];
      ensureUsers = [
        {
          name = "dex";
          ensureDBOwnership = true;
        }
      ];
    };
  };

  # dex reads sops' hash; postgresql.service creates its BindPath
  systemd.services.dex = {
    requires = [ "postgresql.service" ];
    after = [ "postgresql.service" ];
    serviceConfig.EnvironmentFile = config.sops.secrets.dex-password.path;
  };

  # allow self-signed cert
  systemd.services.outline.serviceConfig.Environment =
    "NODE_EXTRA_CA_CERTS=${../../../../../../common/sys/dot/acme/home-local.pem}";

  environment.systemPackages = [ pkgs.outline-export ];

  homelab.backup.scripts.outline = ''
    ${pkgs.outline-export}/bin/outline-export \
      --url "https://notes.home.local" \
      --export-path "$SERVICES_PATH/Outline-export.json.zip" \
      --format json
    chown camdenboren "$SERVICES_PATH/Outline-export.json.zip"
    pg_dump_local outline
    tar_gz_dir /var/lib/outline "$SERVICES_PATH/outline-files.tar.gz"
  '';
}
