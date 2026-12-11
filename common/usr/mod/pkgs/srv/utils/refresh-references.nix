{
  config,
  lib,
  pkgs,
  system,
  ...
}:

let
  isDarwin = lib.hasSuffix "-darwin" system;
  githubTokenFile = "/run/secrets/github";
  script = pkgs.writeShellApplication {
    name = "refresh-references";
    runtimeInputs = with pkgs; [
      coreutils
      gh
    ];
    # SC1090/SC1091: shellcheck can't follow the runtime-only token file.
    excludeShellChecks = lib.optionals isDarwin [
      "SC1090"
      "SC1091"
    ];
    text =
      lib.optionalString isDarwin ''
        set -a
        . ${lib.escapeShellArg githubTokenFile}
        set +a
      ''
      + ''
        refs_dir="''${1:-$HOME/Documents/Repos/Reference/metadata}"
        mkdir -p "$refs_dir"
        work_dir="$(mktemp -d "$refs_dir/.refresh.XXXXXX")"
        trap 'rm -rf "$work_dir"' EXIT

        export GH_PROMPT_DISABLED=1
        failed=0
        fields="number,title,body,url,state,createdAt,updatedAt,closedAt,author,labels"

        for repo in NixOS/nixpkgs nix-darwin/nix-darwin nix-community/home-manager; do
          name="''${repo##*/}"
          echo "Refreshing metadata for $repo"

          for kind in issue pr; do
            json_fields="$fields"
            if [[ "$kind" == pr ]]; then
              json_fields+=",mergedAt,mergeCommit,baseRefName,headRefName"
              filename="$name-prs.json"
            else
              filename="$name-issues.json"
            fi

            if gh "$kind" list --repo "$repo" --state all --limit 1000 \
              --search 'sort:updated-desc' --json "$json_fields" >"$work_dir/$filename" \
              && mv "$work_dir/$filename" "$refs_dir/$filename"; then
              echo "Updated $filename"
            else
              echo "Could not refresh $filename; keeping the previous snapshot" >&2
              failed=1
            fi
          done
        done

        exit "$failed"
      '';
  };
  logPath = "${config.home.homeDirectory}/Library/Logs/refresh-references.log";
in
{
  home.packages = [ script ];

  systemd.user = lib.mkIf (!isDarwin) {
    services.refresh-references = {
      Unit.Description = "Refresh GitHub issues/PRs metadata for Nix reference repos";
      Service = {
        Type = "oneshot";
        ExecStart = "${script}/bin/refresh-references";
        EnvironmentFile = githubTokenFile;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = true;
        UMask = "0027";
      };
    };
    timers.refresh-references = {
      Unit.Description = "Refresh reference metadata daily at 09:30";
      Timer = {
        OnCalendar = "*-*-* 09:30:00";
        AccuracySec = "1s";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };

  launchd.agents.refresh-references = lib.mkIf isDarwin {
    enable = true;
    config = {
      ProgramArguments = [ "${script}/bin/refresh-references" ];
      StartCalendarInterval = {
        Hour = 9;
        Minute = 30;
      };
      RunAtLoad = false;
      StandardOutPath = logPath;
      StandardErrorPath = logPath;
    };
  };
}
