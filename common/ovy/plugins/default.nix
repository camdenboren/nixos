_:

{
  nixpkgs.overlays = [
    (_final: prev: {
      # not in nixpkgs
      audiogridder = prev.callPackage ../../drv/audiogridder { };
      sitala = prev.callPackage ../../drv/sitala { };
      loudmax = prev.callPackage ../../drv/loudmax { };
      ssq = prev.callPackage ../../drv/ssq { };
      britpressor = prev.callPackage ../../drv/britpressor { };
      dxvk-bin = prev.callPackage ../../drv/dxvk-bin { };
      fetish = prev.callPackage ../../drv/fetish { };
      rare = prev.callPackage ../../drv/rare { };
      kotelnikov = prev.callPackage ../../drv/kotelnikov { };
      nova = prev.callPackage ../../drv/nova { };
      freq-echo = prev.callPackage ../../drv/freq-echo { };
      span = prev.callPackage ../../drv/span { };
      ssd = prev.callPackage ../../drv/ssd {
        kits = [ ../../../hosts/main/usr/dot/reaper/tight_loud_cymbals.ssd5kit ];
      };
      maudioplugins = prev.callPackage ../../drv/maudioplugins { };
      abstract-vox = prev.callPackage ../../drv/abstract-vox { };

      # nixpkgs' build, with native-arch optimization and a fix for a
      # use-after-free in `Plugin::work_response()`, which was crashing REAPER
      # when closing projects w/ bypassed plugin instances; more specifically:
      # REAPER skips bypassed FX (no run/notify), leaving the model-load worker
      # pending; on project close it deletes the plugin, then delivers the
      # response to the dead handle. work_response() then writes
      # currentModelPath/schedule through freed memory -> crash
      neural-amp-modeler-lv2 = prev.neural-amp-modeler-lv2.overrideAttrs (old: {
        cmakeFlags = (old.cmakeFlags or [ ]) ++ [
          "-DCMAKE_BUILD_TYPE=Release"
          "-DUSE_NATIVE_ARCH=ON"
        ];

        patches = (old.patches or [ ]) ++ [ ./model-path-fix.patch ];
      });
    })
  ];
}
