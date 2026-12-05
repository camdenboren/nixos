{
  inputs,
  self,
  nixpkgs-unstable,
  ...
}:

let
  hostname = "main";
  system = "x86_64-linux";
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
    inputs.fetch-rs.nixosModules.default
    inputs.home-manager.nixosModules.home-manager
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
    inputs.musnix.nixosModules.musnix
  ];
}
