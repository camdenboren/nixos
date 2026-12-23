{ ... }:

# generate penpot drv after cd'ing here via
# $(curl -o docker-compose.yml https://raw.githubusercontent.com/penpot/penpot/refs/heads/develop/docker/images/docker-compose.yaml && nix run github:aksiksi/compose2nix -- -project=penpot && mv docker-compose.nix penpot.nix && tr docker-compose.yml && fmt)

{
  imports = [
    # Host-specific
    ./actual.nix
    ./alc-calc.nix
    ./backup.nix
    ./bentopdf.nix
    ./chisel.nix
    ./epg.nix
    ./fail2ban.nix
    ./homebox.nix
    ./homepage.nix
    ./immich.nix
    ./jellyfin
    ./kiwix.nix
    ./lubelogger.nix
    ./minica.nix
    ./openobserve
    ./nginx.nix
    ./ntfy-sh.nix
    ./omdb-lookup.nix
    ./open-webui.nix
    ./opengist
    ./outline.nix
    ./penpot.nix
    ./postgresql.nix
    ./readest.nix
    ./tailscale.nix
    ./unbound.nix
    ./vaultwarden.nix
    ./will-be-done
    ./will-be-done-alerts

    # Common
    ../../../../../../common/sys/mod/pkgs/srv/utils
  ];
}
