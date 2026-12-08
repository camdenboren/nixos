{ pkgs }:

pkgs.writeShellScriptBin "lint" ''
  set -euo pipefail
  shopt -s globstar
  failed() {
    echo -e "\n\033[1;31mSome lints failed.\033[0m"
    popd &> /dev/null
    exit 1
  }
  interrupted() {
    echo -e "\n\033[1;33mInterrupted.\033[0m"
    popd &> /dev/null
    exit 0
  }
  trap 'failed' ERR
  trap 'interrupted' INT

  pushd . &> /dev/null
  cd $NH_FLAKE

  echo -e "\033[1;33mstatix...\033[0m"
  statix check

  echo -e "\033[1;33mdeadnix...\033[0m"
  deadnix -f --exclude \
    reference \
    **/hardware-configuration.nix

  echo -e "\n\033[1;32mAll lints succeeded.\033[0m"
  popd &> /dev/null
''
