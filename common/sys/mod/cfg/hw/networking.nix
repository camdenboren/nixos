{
  config,
  lib,
  hostname,
  system,
  ...
}:

let
  isVM = lib.hasSuffix "vm" hostname;
  isWork = lib.hasPrefix "mac" hostname;
  isDarwin = lib.hasSuffix "-darwin" system;
  isLinux = !isDarwin;
  ports = [
    22 # SSH
    53317 # Localsend
  ]
  ++ lib.optionals (hostname == "media") [
    80 # Nginx
    443 # Nginx
  ];
  domains = [
    "home.local"
    "www.home.local"
    "pdf.home.local"
    "alc.home.local"
    "llm.home.local"
    "draw.home.local"
    "ntfy.home.local"
    "util.home.local"
    "omdb.home.local"
    "read.home.local"
    "gist.home.local"
    "media.home.local"
    "design.home.local"
    "archive.home.local"
  ]
  # works in tandem w/ nginx's allow/deny rules to ensure my work device + any
  # VMs can't access nor exfiltrate sensitive info
  ++ lib.optionals (!isWork && !isVM) [
    "dex.home.local"
    "box.home.local"
    "car.home.local"
    "log.home.local"
    "sync.home.local"
    "chat.home.local"
    "todo.home.local"
    "lift.home.local"
    "notes.home.local"
    "image.home.local"
    "money.home.local"
    "vault.home.local"
    "photos.home.local"
    "strata.home.local"
    "unsloth.home.local"
    "sync-main.home.local"
  ];

  # source addresses allowed to reach main's Syncthing sync/discovery ports
  syncthingPeers = [
    "192.168.1.78" # media
    "100.106.23.29" # phone (tailnet)
  ];
  iptablesSyncthingRules = lib.concatMapStringsSep "\n" (
    src:
    lib.concatMapStringsSep "\n"
      (
        { proto, port }:
        "iptables -C nixos-fw -p ${proto} -s ${src} --dport ${toString port} -j nixos-fw-accept 2>/dev/null || iptables -I nixos-fw 1 -p ${proto} -s ${src} --dport ${toString port} -j nixos-fw-accept"
      )
      [
        {
          proto = "tcp";
          port = 22000;
        }
        {
          proto = "udp";
          port = 22000;
        }
        {
          proto = "udp";
          port = 21027;
        }
      ]
  ) syncthingPeers;
  nftSyncthingPeers = lib.concatStringsSep ", " syncthingPeers;
in
lib.recursiveUpdate
  # linux-only
  (lib.optionalAttrs isLinux {
    # trust this cert on all devices
    security.pki.certificateFiles = [ ../../../dot/acme/home-local.pem ];

    networking = {
      hostName = hostname;
      networkmanager.enable = true;

      firewall = {
        allowedTCPPorts = ports;
        allowedUDPPorts = ports;
      }
      // lib.optionalAttrs config.services.tailscale.enable {
        interfaces."${config.services.tailscale.interfaceName}" = {
          allowedTCPPorts = [ 53 ];
          allowedUDPPorts = [ 53 ];
        };
      }
      // lib.optionalAttrs (hostname == "main" && !config.networking.nftables.enable) {
        # only media may reach main's cross-host backends
        extraCommands = ''
          iptables -C nixos-fw -p tcp -s 192.168.1.78 --dport 9090 -j nixos-fw-accept 2>/dev/null || iptables -I nixos-fw 1 -p tcp -s 192.168.1.78 --dport 9090 -j nixos-fw-accept
          iptables -C nixos-fw -p tcp -s 192.168.1.78 --dport 8384 -j nixos-fw-accept 2>/dev/null || iptables -I nixos-fw 1 -p tcp -s 192.168.1.78 --dport 8384 -j nixos-fw-accept
          iptables -C nixos-fw -p tcp -s 192.168.1.78 --dport 11434 -j nixos-fw-accept 2>/dev/null || iptables -I nixos-fw 1 -p tcp -s 192.168.1.78 --dport 11434 -j nixos-fw-accept
          iptables -C nixos-fw -p tcp -s 192.168.1.78 --dport 8888 -j nixos-fw-accept 2>/dev/null || iptables -I nixos-fw 1 -p tcp -s 192.168.1.78 --dport 8888 -j nixos-fw-accept
          iptables -C nixos-fw -p tcp -s 192.168.1.78 --dport 8060 -j nixos-fw-accept 2>/dev/null || iptables -I nixos-fw 1 -p tcp -s 192.168.1.78 --dport 8060 -j nixos-fw-accept
          ${iptablesSyncthingRules}
        '';
      }
      // lib.optionalAttrs (hostname == "main" && config.networking.nftables.enable) {
        extraInputRules = ''
          ip saddr 192.168.1.78 tcp dport { 8060, 8384, 8888, 9090, 11434 } accept
          ip saddr { ${nftSyncthingPeers} } tcp dport 22000 accept
          ip saddr { ${nftSyncthingPeers} } udp dport { 21027, 22000 } accept
        '';
      };

      hosts =
        lib.optionalAttrs (hostname != "media") {
          "192.168.1.78" = domains;
        }
        // lib.optionalAttrs (hostname == "media") {
          "127.0.0.1" = domains;
        };
    };
  })

  # darwin-only
  # networking.hosts was reverted
  # requires $(sudo -s) + $(mv /etc/hosts /etc/hosts.before-nix-darwin)
  # also need to manually drag and drop home-local.pem to keychain access and `Always Trust`
  (
    lib.optionalAttrs isDarwin {
      environment.etc."hosts" = {
        text = ''
          127.0.0.1       localhost
          255.255.255.255 broadcasthost
          ::1             localhost
          192.168.1.78    ${lib.strings.concatStringsSep " " domains}
        '';
      };
    }
  )
