{
  pkgs,
  lib,
  hostname,
  system,
  ...
}:

let
  isDarwin = lib.hasSuffix "-darwin" system;
  cfgKey = if isDarwin then "darwin" else "nixos";
  # main pins media's closure via system.extraDependencies; scan its runtime
  # closure without those so media's findings stay attributed to media
  scanTarget =
    if hostname == "main" then
      ''
        $(nix build --no-link --print-out-paths --impure --expr '
          let
            flake = builtins.getFlake (toString ./.);
            configuration = flake.nixosConfigurations.${hostname}.extendModules {
              modules = [
                ({ lib, ... }: {
                  system.extraDependencies = lib.mkForce [ ];
                })
              ];
            };
          in
          configuration.config.system.build.toplevel
        ')''
    else
      ".#${cfgKey}Configurations.${hostname}.config.system.build.toplevel";
  isVM = lib.hasSuffix "vm" hostname;
  isOllamaServer = hostname == "main" || hostname == "media";
  needsBuilder = system == "x86_64-linux" && hostname != "main" && !isVM;
in
{
  programs.bash = {
    enable = true;

    # a nix config workflow is included:
    #
    #   cdf - cd into $NH_FLAKE
    #   repl - enter nix repl with nixpkgs
    #   fmt - format all nix files in $NH_FLAKE
    #   lint - run statix + deadnix checks on $NH_FLAKE
    #   check - build the current host's test (or given hosts) and trash result
    #   clean - remove unused nix store roots
    #   lgf - open lazygit in $NH_FLAKE
    #   update - update $NH_FLAKE's inputs
    #   bld - build a derivation in cwd
    #   scan - run vulnxscan on the current host
    #   sw - rebuild system and switch immediately
    #   bo - rebuild system and switch on boot
    #   dp - rebuild media (on main) and switch immediately

    shellAliases = {
      bld = "nix-build -E 'with import <nixpkgs> {}; callPackage ./default.nix {}'";
      c = "cd ~ && clear";
      cdf = "cd $NH_FLAKE";
      cdr = "cd ~/Documents/Repos";
      cdt = "cd ~/Documents/Tests";
      clean = if (isDarwin || isVM) then "nh clean all" else "nh clean all -k 2";
      ddg = "lynx -vikeys start.duckduckgo.com/lite/";
      fmt = "fd -t f -e nix . $NH_FLAKE -x nixfmt '{}'";
      i =
        if isDarwin then
          "ifconfig | awk '/inet / && $2 ~ /^192/ {print $2}'"
        else
          "ip addr | awk '/inet 192/ { sub(/\\/.*/, \"\", $2); print $2 }'";
      lg = "lazygit";
      lgf = "lazygit -p $NH_FLAKE";
      ls = "ls -a";
      lsg = "ls | grep";
      repl = "nix repl -f '<nixpkgs>'";
      scan = ''
        cd $NH_FLAKE && \
        ${pkgs.sbomnix}/bin/vulnxscan \
          ${scanTarget} && \
          tmpdir=$(mktemp -d) && \
          trap 'rm -rf "$tmpdir"' EXIT && \
          ${pkgs.rustc}/bin/rustc --edition 2021 -O -C linker=${pkgs.stdenv.cc}/bin/cc ./common/usr/scr/vulnxscan.rs -o "$tmpdir/vulnxscan" && \
          "$tmpdir/vulnxscan"
      '';
      sw =
        if isDarwin then
          "nh darwin switch"
        else
          "nh os switch" + lib.optionalString needsBuilder " --build-host main";
      tr = if isDarwin then "trash" else "gio trash";
      travel = "nh os switch -s travel";
      update = "nix flake update --flake $NH_FLAKE";
      zed =
        lib.optionalString isVM (
          "ZED_ALLOW_EMULATED_GPU=1 " + lib.optionalString (hostname == "macvm") ''WAYLAND_DISPLAY="" ''
        )
        + "zeditor";
      ":q" = "exit";
    }
    # main-specific aliases
    // (
      if (hostname == "main") then
        {
          dp = "nh os switch --target-host media";
          nixos = "quickemu --vm ~/vm/nixos-24.05-gnome.conf --status-quo";
          ubuntu = "quickemu --vm ~/vm/ubuntu-24.04.conf --status-quo";
          windows = "quickemu --vm ~/vm/windows-11.conf --display spice --fullscreen --status-quo";
        }
      else
        { }
    )
    # linux-specific aliases
    // (
      if (!isDarwin) then
        {
          bo = "nh os boot" + lib.optionalString needsBuilder " --build-host main";
        }
      else
        { }
    );

    initExtra =
      lib.optionalString isOllamaServer ''
        export OLLAMA_NOHISTORY=1
      ''
      + ''
        if (( SHLVL > 1 )); then
          export PS1="\n\[\033[1;31m\][shell:\w]\$\[\033[0m\] "
        fi

        mkcd () {
          mkdir $1
          cd $1
        }

        nix () {
          case "$1" in
            build|shell|develop|copy|flake)
              ${pkgs.nix-output-monitor}/bin/nom "$@"
            ;;
            *)
              command nix "$@"
            ;;
          esac
        }

        run () {
          nix run nixpkgs#$1
        }

        shell () {
          NIXPKGS_STRING=""
          for var in "$@"
          do
            VAR_STRING="nixpkgs#''${var} "
            NIXPKGS_STRING+=$VAR_STRING
          done
          nix shell $NIXPKGS_STRING
        }

        updatePkg () {
          ${pkgs.nix-update}/bin/nix-update \
            ${cfgKey}Configurations.${hostname}.pkgs."$@" --flake
        }

        check () {
          cd $NH_FLAKE || return 1
          local sys hosts host
          sys=$(nix eval --raw --impure --expr 'builtins.currentSystem') || return 1
          hosts=("$@")
          (( ''${#hosts[@]} )) || hosts=(${hostname})
          for host in "''${hosts[@]}"; do
            nix build ".#checks.$sys.$host" || return 1
          done
          if [[ -e result || -L result ]]; then
            ${if isDarwin then "trash" else "gio trash"} result
          fi
        }
      '';
  };
}
