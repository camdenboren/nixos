{ pkgs, ... }:

{
  # add new zims via:
  # $(cd /mnt/media/Archives && kiwix-manage library.xml add file.zim)
  services.kiwix-serve = {
    enable = true;
    address = "127.0.0.1";
    port = 9095;
    libraryPath = "/mnt/media/Archives/library.xml";
  };

  # MCP server
  systemd.services.kiwix-mcp = {
    enable = true;
    description = "kiwix-mcp service";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    environment = {
      KIWIX_BASE_URL = "http://localhost:9095";
    };

    serviceConfig = {
      Restart = "always";
      ExecStart = "${pkgs.kiwix-mcp}/bin/kiwix-mcp --transport streamable-http";
      # confine the listening socket to loopback
      IPAddressAllow = [ "localhost" ];
      IPAddressDeny = [ "any" ];
      DynamicUser = true;
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      UMask = "0027";
    };
  };
}
