{ pkgs, ... }:

let
  baseDomain = "home.local";
in
{
  services.chisel = {
    enable = true;
    domain = "lift.${baseDomain}";
    nginx = {
      enable = true;
      virtualHost = {
        forceSSL = true;
        useACMEHost = baseDomain;
      };
    };
  };

  # i'll migrate to a legit pocketbase backup once i figure it out upstream, but
  # this is better than nothing for now
  homelab.backup.scripts.chisel = ''
    ${pkgs.systemd}/bin/systemctl stop chisel
    trap "${pkgs.systemd}/bin/systemctl start chisel" EXIT
    tar_gz_dir /var/lib/chisel "$SERVICES_PATH/chisel.tar.gz"
  '';
}
