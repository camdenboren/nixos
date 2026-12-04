{
  pkgs,
  lib,
  hostname,
  ...
}:

{
  services.ollama = {
    enable = true;
    # ollama has no auth; main admits media and media's nginx is the
    # authenticated ingress w/ the firewall being the gate
    host = if hostname == "main" then "0.0.0.0" else "127.0.0.1";
    package = lib.mkIf (hostname == "media") pkgs.ollama-vulkan;
    acceleration = lib.mkIf (hostname == "main") "cuda";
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
