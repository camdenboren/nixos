using Workerd = import "/workerd/workerd.capnp";

const config :Workerd.Config = (
  services = [
    (
      name = "main",
      worker = (
        modules = [
          ( name = "index.js", esModule = embed "index.js" ),
          ( name = "index_bg.wasm", wasm = embed "index_bg.wasm" ),
        ],
        bindings = [
          ( name = "WBD_SERVER_URL", fromEnvironment = "WBD_SERVER_URL" ),
          ( name = "WBD_SPACE_ID", fromEnvironment = "WBD_SPACE_ID" ),
          ( name = "NTFY_TOPIC", fromEnvironment = "NTFY_TOPIC" ),
          ( name = "NTFY_URL", fromEnvironment = "NTFY_URL" ),
          ( name = "WBD_API_TOKEN", fromEnvironment = "WBD_API_TOKEN" ),
          ( name = "SCHEDULE_HOUR", fromEnvironment = "SCHEDULE_HOUR" ),
        ],
        compatibilityDate = "2026-12-09",
      ),
    ),
    (
      name = "cron",
      worker = (
        modules = [ ( name = "cron.js", bundled = "/workerd/cron.js" ) ],
        compatibilityDate = "2026-01-01",
        compatibilityFlags = [ "service_binding_extra_handlers" ],
        bindings = [
          ( name = "SCHEDULE", durableObjectNamespace = "Schedule" ),
          (
            name = "CRONS",
            json = "{\"main\": [\"0 * * * *\"]}",
          ),
          ( name = "main", service = "main" ),
        ],
        durableObjectNamespaces = [
          ( className = "Schedule", uniqueKey = "Schedule", enableSql = true ),
        ],
        durableObjectStorage = ( localDisk = "cron-storage" ),
      ),
    ),
    ( name = "cron-storage", disk = ( path = "cron-storage", writable = true ) ),
    (
      name = "internet",
      network = (
        allow = ["public", "private"],
        # https fetches need tlsOptions or the network service fails with
        # "this client has no TLS configuration"
        tlsOptions = (
          trustBrowserCas = true,
          trustedCertificates = [ embed "home-local.pem" ],
        ),
      ),
    ),
  ],
);
