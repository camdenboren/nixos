{
  inputs,
  self,
  nixpkgs-unstable,
  ...
}:

let
  hostname = "media";
  system = "x86_64-linux";
  rice = "coral";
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
      rice
      pkgs-unstable
      ;
  };
  modules = [
    ./sys
    inputs.chisel.nixosModules.default
    inputs.alc-calc.nixosModules.default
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
            rice
            pkgs-unstable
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
