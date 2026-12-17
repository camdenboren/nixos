{ pkgs, lib, ... }:

{
  virtualisation = {
    spiceUSBRedirection = {
      enable = true;
    };
  };

  # workaround for https://github.com/NixOS/nixpkgs/issues/311807; requires
  # setting the following in any consuming vm configs:
  #
  # ```conf
  # network="none"
  # extra_args="-nic bridge,br=br0,model=virtio-net-pci,helper=/run/wrappers/bin/qemu-bridge-helper"
  # ```
  security.wrappers.qemu-bridge-helper = {
    source = lib.mkForce "${pkgs.qemu_kvm}/libexec/qemu-bridge-helper";
    owner = "root";
    group = "root";
    setuid = true;
  };

  # br0 bridges eno1 onto the LAN so VMs (mainvm) get their own mac +
  # dhcp lease and are distinguishable from main by source ip, which is
  # what nginx's allow/deny lists on media key off of (see
  # hosts/media/sys/mod/pkgs/srv/nginx.nix)
  networking.networkmanager.ensureProfiles.profiles = {
    br0 = {
      connection = {
        id = "br0";
        type = "bridge";
        interface-name = "br0";
        autoconnect = "true";
      };
      bridge = {
        interface-name = "br0";
      };
      ipv4.method = "auto";
    };

    "eno1-br0" = {
      connection = {
        id = "eno1-br0";
        type = "ethernet";
        interface-name = "eno1";
        controller = "br0";
        port-type = "bridge";
        autoconnect = "true";
        autoconnect-priority = "10";
      };
    };
  };

  # qemu expects this to exist to run the vm in bridged mode
  environment.etc."qemu/bridge.conf".text = ''
    allow br0
  '';
}
