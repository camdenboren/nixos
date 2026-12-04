{
  config,
  ...
}:

let
  domain = "chat.home.local";
in
{
  services.open-webui = {
    enable = true;
    # OLLAMA_API_CONFIGS comes from sops
    environmentFile = config.sops.secrets.llm-openwebui.path;
    environment = {
      DO_NOT_TRACK = "True";
      SCARF_NO_ANALYTICS = "True";
      ANONYMIZED_TELEMETRY = "False";
      ENABLE_WEBSOCKET_SUPPORT = "True";
      CORS_ALLOW_ORIGIN = "https://${domain}";
      OLLAMA_BASE_URLS = "https://llm.home.local;http://localhost:11434";
    };
  };
}
