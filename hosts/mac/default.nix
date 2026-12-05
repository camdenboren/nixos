{
  inputs,
  self,
  nixpkgs-unstable,
  ...
}:

let
  hostname = "mac";
  system = "aarch64-darwin";
  rice = "shinjuku";
  pkgs-unstable = import nixpkgs-unstable {
    inherit system;
    config.allowUnfree = true;
  };
in
{
  specialArgs = {
    inherit
      inputs
      self
      hostname
      system
      pkgs-unstable
      ;
  };
  modules = [
    ./sys
    inputs.fetch-rs.darwinModules.default
    inputs.chatbot-util.darwinModules.default
    inputs.home-manager.darwinModules.home-manager
    {
      home-manager = {
        extraSpecialArgs = {
          inherit
            inputs
            self
            hostname
            system
            pkgs-unstable
            rice
            ;
        };
        backupFileExtension = "backup";
        users = {
          "camdenboren" = import ./usr;
        };
      };
    }
    inputs.nix-homebrew.darwinModules.nix-homebrew
    {
      nix-homebrew = {
        enable = true;
        user = "camdenboren";
        autoMigrate = false;
      };
    }
  ];
}
