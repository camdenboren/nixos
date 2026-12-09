_:

{
  nixpkgs.overlays = [
    (_final: prev: {
      # not in nixpkgs
      actual-cli = prev.callPackage ../drv/actual-cli { };
      drawio = prev.callPackage ../drv/drawio { };
      epg = prev.callPackage ../drv/epg { };
      omdb-lookup = prev.callPackage ../drv/omdb-lookup { };
      outline-export = prev.callPackage ../drv/outline-export { };
      will-be-done = prev.callPackage ../drv/will-be-done { };
      workerd = prev.callPackage ../drv/workerd { };
      container-images = prev.callPackage ../drv/container-images { };
    })
  ];
}
