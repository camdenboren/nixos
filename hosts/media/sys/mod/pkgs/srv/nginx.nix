{
  pkgs,
  config,
  lib,
  ...
}:

let
  baseDomain = "home.local";
  ips = {
    loopback = "::1";
    tv = "100.108.6.126";
    mac = "192.168.1.93";
    main = "192.168.1.88";
    media = "192.168.1.78";
    mainvm = "192.168.1.84";
    localhost = "127.0.0.1";
    phone = "100.106.23.29";
  };
  urls = {
    mac = "http://${ips.mac}";
    main = "http://${ips.main}";
    base = "http://${ips.localhost}";
  };
  ports = {
    dex = toString 5556;
    box = toString 7745;
    car = toString 5000;
    log = toString 5080;
    llm = toString 11434;
    chat = toString 8080;
    sync = toString 8384;
    draw = toString 9040;
    ntfy = toString 2586;
    util = toString 8080;
    omdb = toString 6000;
    gist = toString 6157;
    read = toString 3030;
    notes = toString 3000;
    media = toString 8096;
    image = toString 9090;
    money = toString 4000;
    vault = toString 8222;
    photos = toString 2283;
    design = toString 9001;
    strata = toString 8060;
    archive = toString 9095;
    unsloth = toString 8888;
    homepage = toString 8082;
  };
  domains = {
    www = "www.${baseDomain}";
    dex = "dex.${baseDomain}";
    box = "box.${baseDomain}";
    car = "car.${baseDomain}";
    log = "log.${baseDomain}";
    llm = "llm.${baseDomain}";
    gist = "gist.${baseDomain}";
    chat = "chat.${baseDomain}";
    sync = "sync.${baseDomain}";
    draw = "draw.${baseDomain}";
    ntfy = "ntfy.${baseDomain}";
    util = "util.${baseDomain}";
    lift = "lift.${baseDomain}";
    omdb = "omdb.${baseDomain}";
    read = "read.${baseDomain}";
    notes = "notes.${baseDomain}";
    media = "media.${baseDomain}";
    image = "image.${baseDomain}";
    money = "money.${baseDomain}";
    vault = "vault.${baseDomain}";
    photos = "photos.${baseDomain}";
    design = "design.${baseDomain}";
    strata = "strata.${baseDomain}";
    archive = "archive.${baseDomain}";
    unsloth = "unsloth.${baseDomain}";
    syncMain = "sync-main.${baseDomain}";
  };

  # leveraged via `extraConfig` to restrict access to vHosts based on ip
  allClients = lib.attrValues ips;
  sensitiveClients = [
    ips.main
    ips.media
    ips.phone
    ips.loopback
    ips.localhost
  ];
  commonClients = sensitiveClients ++ [
    ips.mac
    ips.mainvm
  ];
  allowFrom = addrs: lib.concatMapStringsSep "\n" (ip: "allow ${ip};") addrs + "\n" + "deny all;";
  allAccess = allowFrom allClients;
  commonAccess = allowFrom commonClients;
  sensitiveAccess = allowFrom sensitiveClients;

  # not included in the existing recommendedProxySettings
  proxyHeaders = ''
    proxy_set_header X-Forwarded-Protocol $scheme;
  '';
  # `SAMEORIGIN` worked, but `frame-ancestors` enables embeds in outline for any
  # static site
  staticHeaders = ''
    add_header Content-Security-Policy "frame-ancestors 'self' https://${domains.notes}" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
  '';
in
{
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    # the nginx logs indicated the default of 64 is
    # insufficient, presumably because i'm hitting a large
    # number of sites
    appendHttpConfig = ''
      proxy_headers_hash_bucket_size 128;
      # brute-force protection for password/token endpoints
      limit_req_zone $binary_remote_addr zone=login:10m rate=10r/m;
      limit_req_zone $binary_remote_addr zone=api:10m rate=60r/m;
      limit_req_status 429;
      # fail closed: any server/location that does not set its own `allow`/`deny`
      # is denied by default
      deny all;
    '';

    virtualHosts = {
      "${baseDomain}" = {
        default = true;
        forceSSL = true;
        enableACME = true;
        extraConfig = commonAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.homepage}";
            extraConfig = proxyHeaders;
          };
        };
      };

      # redirect wwwDomain -> baseDomain
      "${domains.www}" = {
        addSSL = true;
        useACMEHost = baseDomain;
        globalRedirect = baseDomain;
        extraConfig = commonAccess;
      };

      "${domains.chat}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.chat}";
            proxyWebsockets = true;
            extraConfig = proxyHeaders;
          };
        };
      };

      "${domains.media}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = allAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.media}";
            extraConfig = proxyHeaders + ''
              proxy_buffering off;
            '';
          };

          "/socket" = {
            proxyPass = "${urls.base}:${ports.media}";
            proxyWebsockets = true;
            extraConfig = proxyHeaders;
          };

          # XMLTV guide written by `epg-guide`, so Jellyfin (and other clients)
          # can consume it by URL
          "/epg/" = {
            alias = "/var/lib/epg/";
            extraConfig = ''
              add_header Cache-Control "public, max-age=300" always;
            '';
          };
        };
      };

      "${domains.sync}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.sync}";
            # disable the include so only one Host header is sent; syncthing
            # rejects duplicate Host headers
            recommendedProxySettings = false;
            extraConfig = proxyHeaders + ''
              # media's loopback GUI requires a localhost Host header
              proxy_set_header Host localhost;
              proxy_set_header X-Real-IP $remote_addr;
              proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
              proxy_set_header X-Forwarded-Proto $scheme;
              proxy_set_header X-Forwarded-Host $host;
              proxy_set_header X-Forwarded-Server $hostname;
              proxy_http_version 1.1;
              proxy_set_header Connection "";
            '';
          };
        };
      };

      "${domains.syncMain}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.main}:${ports.sync}";
            extraConfig = proxyHeaders;
          };
        };
      };

      "${domains.image}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            # main only admits media; InvokeAI runs with host networking
            proxyPass = "${urls.main}:${ports.image}";
            extraConfig = proxyHeaders;
          };
        };
      };

      "${domains.notes}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations."/" = {
          proxyPass = "${urls.base}:${ports.notes}";
          proxyWebsockets = true;
          extraConfig = ''
            proxy_set_header X-Scheme $scheme;
          '';
        };
      };

      "${domains.gist}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations."/" = {
          proxyPass = "${urls.base}:${ports.gist}";
          extraConfig = proxyHeaders + ''
            client_max_body_size 50M;
          '';
        };
      };

      "${domains.dex}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.dex}";
            proxyWebsockets = true;
          };
          "/auth" = {
            proxyPass = "${urls.base}:${ports.dex}";
            extraConfig = "limit_req zone=login burst=5 nodelay;";
          };
          "/token" = {
            proxyPass = "${urls.base}:${ports.dex}";
            extraConfig = "limit_req zone=login burst=5 nodelay;";
          };
        };
      };

      "${domains.photos}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations."/" = {
          proxyPass = "${urls.base}:${ports.photos}";
          proxyWebsockets = true;
          extraConfig = ''
            client_max_body_size 50000M;
            proxy_read_timeout   600s;
            proxy_send_timeout   600s;
            send_timeout         600s;
          '';
        };
      };

      "${domains.archive}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.archive}";
            extraConfig = proxyHeaders;
          };
        };
      };

      "${domains.design}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = ''
          client_max_body_size 31457280;
        ''
        + commonAccess;

        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.design}";
            extraConfig = proxyHeaders + ''
              proxy_redirect off;
              proxy_set_header X-Scheme $scheme;
            '';
          };

          "/ws/notifications" = {
            proxyPass = "${urls.base}:${ports.design}/ws/notifications";
            proxyWebsockets = true;
          };
        };
      };

      "${domains.draw}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        locations."/" = {
          root = "${pkgs.drawio}";
          index = "index.html";
          tryFiles = "$uri $uri/ /index.html";
        };
        extraConfig = staticHeaders + "\n" + commonAccess;
      };

      "${domains.omdb}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations = {
          "/" = {
            root = "${pkgs.omdb-lookup}";
            index = "index.html";
            tryFiles = "$uri $uri/ /index.html";
            extraConfig = staticHeaders;
          };
          "/api/" = {
            proxyPass = "${urls.base}:${ports.omdb}/";
            extraConfig = proxyHeaders;
          };
        };
      };

      "${domains.ntfy}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.ntfy}";
            proxyWebsockets = true;
            extraConfig = proxyHeaders + ''
              proxy_connect_timeout 3m;
              proxy_send_timeout 3m;
              proxy_read_timeout 3m;
              client_max_body_size 0; # Stream request body to backend
            '';
          };
        };
      };

      "${domains.util}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.mac}:${ports.util}";
            extraConfig = proxyHeaders + ''
              proxy_read_timeout 5m;
            '';
            # generate hash w/ the following (you'll be prompted for the password after running)
            # $(nix-shell --packages apacheHttpd --run 'htpasswd -B -c OUTPUT_FILENAME admin')
            basicAuthFile = config.sops.secrets.chatbot-util.path;
          };
        };
      };

      "${domains.llm}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations."/" = {
          proxyPass = "${urls.main}:${ports.llm}";
          extraConfig = proxyHeaders + ''
            limit_req zone=api burst=30 nodelay;
            proxy_http_version 1.1;
            proxy_set_header Connection "";
            proxy_buffering off;
            proxy_request_buffering off;
            proxy_read_timeout 600s;
            proxy_send_timeout 600s;
          '';
          basicAuthFile = config.sops.secrets.llm-htpasswd.path;
        };
      };

      "${domains.unsloth}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations."/" = {
          proxyPass = "${urls.main}:${ports.unsloth}";
          proxyWebsockets = true;
          extraConfig = proxyHeaders + ''
            proxy_buffering off;
            proxy_request_buffering off;
            proxy_read_timeout 600s;
            proxy_send_timeout 600s;
          '';
        };
      };

      "${domains.strata}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations."/" = {
          proxyPass = "${urls.main}:${ports.strata}";
          proxyWebsockets = true;
          extraConfig = proxyHeaders + ''
            proxy_buffering off;
            proxy_request_buffering off;
            proxy_read_timeout 600s;
            proxy_send_timeout 600s;
          '';
        };
      };

      "${domains.box}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.box}";
            proxyWebsockets = true;
            extraConfig = proxyHeaders;
          };
        };
      };

      "${domains.log}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.log}";
          };
        };
      };

      "${domains.car}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.car}";
            proxyWebsockets = true;
            extraConfig = proxyHeaders + ''
              client_max_body_size 50000M;
              proxy_redirect off;
            '';
          };
        };
      };

      "${domains.money}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = sensitiveAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.money}";
            extraConfig = proxyHeaders + ''
              # Prevents header duplication between Upstream and Proxy
              proxy_hide_header Cross-Origin-Embedder-Policy;
              proxy_hide_header Cross-Origin-Opener-Policy;

              # Explicitly set mandatory security headers
              add_header Cross-Origin-Embedder-Policy "require-corp" always;
              add_header Cross-Origin-Opener-Policy "same-origin" always;
              add_header Origin-Agent-Cluster "?1" always;
            '';
          };
        };
      };

      # vaultwarden's module creates the vhost
      "${domains.vault}" = {
        useACMEHost = baseDomain;
        extraConfig = proxyHeaders + "\n" + sensitiveAccess;
        locations = {
          "/identity/" = {
            proxyPass = "${urls.base}:${ports.vault}";
            extraConfig = "limit_req zone=api burst=30 nodelay;";
          };
          "/admin" = {
            proxyPass = "${urls.base}:${ports.vault}";
            extraConfig = "limit_req zone=login burst=5 nodelay;";
          };
        };
      };

      "${domains.read}" = {
        forceSSL = true;
        useACMEHost = baseDomain;
        extraConfig = commonAccess;
        locations = {
          "/" = {
            proxyPass = "${urls.base}:${ports.read}";
            extraConfig = proxyHeaders + ''
              # Readest accepts inbox files up to 40 MB through next, which
              # would otw. be truncated by nginx
              client_max_body_size 64M;
            '';
          };

          "/auth/v1/" = {
            proxyPass = "${urls.base}:8010";
            extraConfig = proxyHeaders + ''
              limit_req zone=api burst=30 nodelay;
            '';
          };

          "/rest/v1/" = {
            proxyPass = "${urls.base}:8010";
            extraConfig = proxyHeaders;
          };

          # bucket root would allow anonymous listing; expose objects only
          "= /readest-files" = {
            return = 403;
          };
          "= /readest-files/" = {
            return = 403;
          };

          "/readest-files/" = {
            proxyPass = "${urls.base}:9000";
            extraConfig = proxyHeaders + ''
              proxy_http_version 1.1;
              proxy_set_header Connection "";
              proxy_set_header Accept-Encoding "identity";
              client_max_body_size 0;
              proxy_request_buffering off;
              proxy_buffering off;
            '';
          };
        };
      };

      # Created by their respective service modules, so add the access rules here
      "alc.${baseDomain}".extraConfig = commonAccess;
      "pdf.${baseDomain}".extraConfig = commonAccess;
      "todo.${baseDomain}".extraConfig = sensitiveAccess;
      "lift.${baseDomain}".extraConfig = sensitiveAccess;
    };
  };

  # exclusively enabled for the minica implementation as
  # public CA renewal fails due to the domain being invalid.
  # see `./minica.nix` for the additional wiring
  security.acme = {
    acceptTerms = true;
    certs."${baseDomain}" = {
      extraDomainNames = builtins.attrValues domains;
      inherit (config.services.nginx) group;
    };
  };
}
