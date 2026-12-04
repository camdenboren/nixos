{
  pkgs,
  lib,
  ...
}:

let
  lanAddress = "192.168.1.93";
  mediaAddress = "192.168.1.78";
  port = 8080;
in
{
  services.chatbot-util = {
    enable = true;
    host = "127.0.0.1";
  };

  # nix-darwin has no port firewall; socat restricts peers to media.
  launchd.daemons.chatbot-util-lan = {
    command = lib.escapeShellArgs [
      "${pkgs.socat}/bin/socat"
      "TCP-LISTEN:${toString port},bind=${lanAddress},fork,reuseaddr,range=${mediaAddress}/32"
      "TCP:127.0.0.1:${toString port}"
    ];
    serviceConfig = {
      RunAtLoad = true;
      KeepAlive = true;
    };
  };
}
