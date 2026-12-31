{ hostname, ... }:

let
  # media runs it in a service as a distinct user (for open-webui) so this avoids
  # permissions issues
  selfSignedCerts = hostname != "media";
  certPath = ../sys/dot/acme/home-local.pem;
in
{
  nixpkgs.overlays = [
    (_final: prev: {
      kiwix-mcp = prev.callPackage ../drv/kiwix-mcp { inherit selfSignedCerts certPath; };
      pi-acp = prev.callPackage ../drv/pi-acp { };
      pi-lsp = prev.callPackage ../drv/pi-lsp { };
      pi-sandbox = prev.callPackage ../drv/pi-sandbox { };
      pi-permission-system = prev.callPackage ../drv/pi-permission-system { };
      strata-cli = prev.callPackage ../drv/strata-cli { };
    })
  ];
}
