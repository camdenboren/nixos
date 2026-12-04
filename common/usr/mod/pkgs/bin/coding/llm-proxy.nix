# zed's ollama `api_url` settings (language_models + edit_predictions) take a
# bare URL with no headers or CA override, so this loopback proxy adds the basic
# auth header and trusts the local acme CA when forwarding to llm.home.local
{
  pkgs,
  lib,
  system,
  ...
}:

let
  isDarwin = lib.hasSuffix "-darwin" system;
  ca = ../../../../../sys/dot/acme/home-local.pem;

  caddyfile = pkgs.writeText "llm-proxy.Caddyfile" ''
    {
      auto_https off
      admin off
    }

    http://127.0.0.1:11435 {
      reverse_proxy https://llm.home.local {
        header_up Host llm.home.local
        # read per request; Caddy trims the trailing newline
        header_up Authorization "{file./run/secrets/llm-basic}"
        transport http {
          tls_trusted_ca_certs ${ca}
        }
      }
    }
  '';

  caddy = "${pkgs.caddy}/bin/caddy run --config ${caddyfile} --adapter caddyfile";
in
lib.optionalAttrs isDarwin {
  launchd.agents.llm-proxy = {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.caddy}/bin/caddy"
        "run"
        "--config"
        "${caddyfile}"
        "--adapter"
        "caddyfile"
      ];
      RunAtLoad = true;
      KeepAlive = true;
    };
  };
}
// lib.optionalAttrs (!isDarwin) {
  systemd.user.services.llm-proxy = {
    Unit.Description = "Loopback Basic-auth proxy for llm.home.local";
    Service = {
      ExecStart = caddy;
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
