{
  lib,
  pkgs,
  pkgs-unstable,
  inputs,
  ...
}:
let
  # symlink the upstream source of each reference repo, resolved at eval time
  # from the *current* versions pinned by this flake: flake inputs resolve to
  # their checked-out source, and nixpkgs packages expose the fetched source
  # via `.src`
  sources = {
    nixpkgs = inputs.nixpkgs.outPath;
    nix-darwin = inputs.nix-darwin.outPath;
    home-manager = inputs.home-manager.outPath;
    readest = inputs.readest-src.outPath;
    will-be-done = pkgs.will-be-done.src;

    jellyfin = pkgs.jellyfin.src;
    zed = pkgs-unstable.zed-editor.src;
    fail2ban = pkgs.fail2ban.src;
    immich = pkgs.immich.src;
    actual = pkgs.actual-server.src;
    lubelogger = pkgs.lubelogger.src;
    outline = pkgs.outline.src;
    postgres = pkgs.postgresql.src;
    vaultwarden = pkgs.vaultwarden.src;
    ghostty = pkgs.ghostty.src;
  };

  targetDir = "Documents/Repos/Reference";

  referenceLinks = lib.mapAttrs' (
    name: src: lib.nameValuePair "${targetDir}/${name}" { source = src; }
  ) sources;
in
{
  home.file = referenceLinks;
}
