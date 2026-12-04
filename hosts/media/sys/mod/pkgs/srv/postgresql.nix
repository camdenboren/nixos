{ lib, ... }:

{
  # keep host auth strong; services use the peer socket
  services.postgresql = {
    settings.password_encryption = "scram-sha-256";
    authentication = lib.mkForce ''
      local all postgres         peer map=postgres
      local all all              peer
      host  all all 127.0.0.1/32 scram-sha-256
      host  all all ::1/128      scram-sha-256
    '';
  };
}
