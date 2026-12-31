{
  inputs,
  lib,
  hostname,
  system,
  ...
}:

let
  isDarwin = lib.hasSuffix "-darwin" system;
  shared = {
    fetch-rs = { };
    nut = {
      key = "password";
      restartUnits = [
        "upsd.service"
        "upsmon.service"
      ];
    };
    vector.restartUnits = [ "vector.service" ];
    nixbuild.key = "ssh_key";
    github = {
      owner = "camdenboren";
    };
    llm-basic = {
      sopsFile = ./llm.yaml;
      key = "basic";
      owner = "camdenboren";
      mode = "0400";
    };
    llm-unsloth = {
      sopsFile = ./llm.yaml;
      key = "unsloth";
      owner = "camdenboren";
      mode = "0400";
    };
    llm-strata = {
      sopsFile = ./llm.yaml;
      key = "strata";
      owner = "camdenboren";
      mode = "0400";
    };
  };
  secrets =
    {
      main = shared // {
        healthcheck.restartUnits = [ "healthcheck.service" ];
      };
      media = shared // {
        backup = { };
        # Outline reads this directly; Dex's privileged setup can also read it.
        dex = {
          key = "client_secret";
          owner = "outline";
          restartUnits = [
            "dex.service"
            "outline.service"
          ];
        };
        homebox = {
          key = "pepper";
          restartUnits = [ "homebox.service" ];
        };
        omdb-lookup.restartUnits = [ "omdb-lookup.service" ];
        will-be-done-alerts.restartUnits = [ "will-be-done-alerts.service" ];
        openobserve.restartUnits = [ "openobserve.service" ];
        penpot.restartUnits = [
          "podman-penpot-penpot-postgres.service"
          "podman-penpot-penpot-backend.service"
          "podman-penpot-penpot-exporter.service"
        ];
        dex-password = {
          sopsFile = ./dex.yaml;
          key = "password_env";
          restartUnits = [ "dex.service" ];
        };
        chatbot-util = {
          key = "htpasswd";
          owner = "nginx";
          mode = "0400";
          restartUnits = [ "nginx.service" ];
        };
        llm-htpasswd = {
          sopsFile = ./llm.yaml;
          key = "htpasswd";
          owner = "nginx";
          mode = "0400";
          restartUnits = [ "nginx.service" ];
        };
        llm-openwebui = {
          sopsFile = ./llm.yaml;
          key = "environment";
          restartUnits = [ "open-webui.service" ];
        };
        readest.restartUnits = [
          "podman-supabase-db.service"
          "podman-supabase-auth.service"
          "podman-supabase-rest.service"
          "podman-supabase-kong.service"
          "podman-readest-rustfs.service"
          "podman-readest-client.service"
          "readest-migrations.service"
          "readest-rustfs-setup.service"
        ];
        readest-client.restartUnits = [
          "podman-readest-client.service"
        ];
        tailscale.key = "auth_key";
        vaultwarden.restartUnits = [ "vaultwarden.service" ];
      };
      # The macOS wrapper sources the file as this user.
      mac = {
        fetch-rs.owner = "camdenboren";
        github.owner = "camdenboren";
        inherit (shared) llm-basic;
      };
    }
    .${hostname};
in
{
  imports = [
    (if isDarwin then inputs.sops-nix.darwinModules.sops else inputs.sops-nix.nixosModules.sops)
  ];

  sops = {
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    gnupg.sshKeyPaths = [ ];

    secrets = lib.mapAttrs (
      name: settings:
      {
        sopsFile = ./. + "/${name}.yaml";
        key = "environment";
      }
      # most services currently leverage the `environment` key, though this
      # overrides it w/ specific attrs specified above
      // settings
    ) secrets;
  };
}
