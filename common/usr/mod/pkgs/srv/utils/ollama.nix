{
  pkgs-unstable,
  hostname,
  ...
}:

{
  services.ollama = {
    enable = true;
    # ollama has no auth; main admits media and media's nginx is the
    # authenticated ingress w/ the firewall being the gate
    host = if hostname == "main" then "0.0.0.0" else "127.0.0.1";
    package =
      if hostname == "media" then
        pkgs-unstable.ollama-vulkan
      else
        pkgs-unstable.ollama-cuda.overrideAttrs (old: {
          version = "0.40.21";
          src = pkgs-unstable.fetchFromGitHub {
            owner = "ollama";
            repo = "ollama";
            tag = "v0.40.21";
            hash = "sha256-Xz5NVnrMuJIWb5iMhsDB/66d2V4rzuiRJUI7nxVaznk=";
          };
          vendorHash = "sha256-uve9hwFUf+AJC05tu8R5jii6llDGyEe3ZCxnnvede78=";
          # 0.40.21 wants b12973, not b12177.
          passthru = (old.passthru or { }) // {
            llamaCppVersion = "b12973";
            llamaCppSrc = pkgs-unstable.fetchFromGitHub {
              owner = "ggml-org";
              repo = "llama.cpp";
              tag = "b12973";
              hash = "sha256-sgTY3x8G5wCiMdUd33k+OYpYAS4Z6Z3jnHBx0GTHZrc=";
            };
          };
          # fixes cuda per https://github.com/NixOS/nixpkgs/pull/594247
          buildInputs = (old.buildInputs or [ ]) ++ [ pkgs-unstable.cudaPackages.cuda_nvml_dev ];
        });
    environmentVariables = {
      OLLAMA_MAX_LOADED_MODELS = "3";
      OLLAMA_NUM_PARALLEL = "4";
      OLLAMA_MAX_QUEUE = "512";
      OLLAMA_CONTEXT_LENGTH = "131072";
      OLLAMA_KEEP_ALIVE = "30m";
      # `OLLAMA_NOHISTORY=1` is also set in `bash.nix` since it only applies
      # to CLI invocations of `ollama run`
    };
  };
}
