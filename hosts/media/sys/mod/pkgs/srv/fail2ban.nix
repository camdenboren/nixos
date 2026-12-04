_:

{
  # ban repeated nginx rate-limit and auth failures
  services.fail2ban = {
    enable = true;
    jails = {
      nginx-limit-req.settings = {
        backend = "systemd";
        journalmatch = "_SYSTEMD_UNIT=nginx.service";
        maxretry = 5;
        findtime = 600;
        bantime = 3600;
      };
      nginx-http-auth.settings = {
        backend = "systemd";
        journalmatch = "_SYSTEMD_UNIT=nginx.service";
        maxretry = 5;
        findtime = 600;
        bantime = 3600;
      };
    };
  };
}
