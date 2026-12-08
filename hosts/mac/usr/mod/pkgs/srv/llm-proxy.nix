# Loopback proxy that forwards to https://llm.home.local, adding the Basic auth
# header from `/run/secrets/llm-basic` and trusting the local acme CA.
#
# mac-only: chatbot-util is the sole consumer -- it takes a bare upstream URL
# with no way to set a header or CA bundle
{ pkgs, ... }:

let
  ca = ../../../../../../common/sys/dot/acme/home-local.pem;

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
in
{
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
