{
  nixosConfiguration,
  pkgs,
}:

let
  inherit (pkgs) lib;
  inherit (lib) mkForce;
in
pkgs.testers.runNixOSTest {
  name = "main";
  imports = [
    (import ../smoke.nix {
      inherit pkgs nixosConfiguration;
      appChecks = [
        {
          name = "reaper";
          ocr = [ "Scanning VST" ];
        }
        {
          name = "unsloth-desktop";
          ocr = [ "Get Started" ];
        }
      ];
      checkExtraApps = true;
      checkExtraClis = true;
      checkOllama = true;
      checkExtraServices = true;
      checkExtraUserServices = true;
      serviceChecks = [
        "podman-invokeai-invokeai-cuda"
      ];
      extraChecks = ''
        # oneshot user services create the expected resources
        with subtest("replace-configs prepares `reaper.ini`"):
            machine.succeed("test -s /home/camdenboren/.config/REAPER/reaper.ini")

        with subtest("install-plugins prepares Wine prefix"):
            machine.succeed("test -d /home/camdenboren/.wine/drive_c/windows/system32")
            machine.succeed("test -f /home/camdenboren/.wine/drive_c/windows/system32/dxgi.dll")
            machine.succeed("test -L /home/camdenboren/.wine/drive_c/ProgramData/MeldaProduction")
            machine.succeed("test -L /home/camdenboren/.wine/drive_c/ProgramData/samples/SSD5Library")
      '';
    })
  ];

  nodes.machine = {
    # no gpu
    hardware.nvidia-container-toolkit.enable = mkForce false;

    # no cross-host tests w/ current smoke test
    systemd.services.healthcheck.enable = mkForce false;

    # does nothing until unsloth-desktop installs everything, which can't happen
    # w/o network access
    home-manager.users.camdenboren.systemd.user.services.unsloth-studio.Install.WantedBy = mkForce [ ];

    # same for strata: no profile until `strata launch` has run (no network
    # access), and the engine needs a GPU this VM lacks
    home-manager.users.camdenboren.systemd.user.services.strata.Install.WantedBy = mkForce [ ];

    # the InvokeAI container bind-mounts these host paths, and podman refuses
    # to start if they're missing
    systemd.tmpfiles.rules = [
      "d /home/camdenboren/.cache 0755 camdenboren users -"
      "d /home/camdenboren/.cache/huggingface 0755 camdenboren users -"
      "d /home/camdenboren/invokeai 0755 camdenboren users -"
    ];

    # the CUDA device needs the nvidia CDI spec, which this VM lacks; keep in
    # sync with the other options in hosts/main/sys/mod/pkgs/srv/invokeai.nix
    virtualisation.oci-containers.containers."invokeai-invokeai-cuda".extraOptions = mkForce [
      "--network=host"
    ];

    # podman unpacks the ~9.6 GB InvokeAI archive onto the disk while loading
    # it; <25 GB ran out of space mid-run. Built on nixbuild.net in CI.
    virtualisation.diskSize = 32 * 1024;
  };
}
