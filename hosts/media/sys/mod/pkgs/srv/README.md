# Homelab

[default.nix](default.nix) imports each service module plus shared system utilities. Most applications use native NixOS services; Penpot uses Podman containers and draw.io is served directly from `pkgs.drawio`. Vector ships journald logs and a variety of hardware metrics (including the UPSs via the [upsMetrics](../../../../../../common/usr/scr/upsMetrics.nix) script) to the OpenObserve observability backend.

## Routing

[nginx.nix](nginx.nix) maps `home.local` to Homepage and application subdomains to
backends. Unless specified below, backend addresses are `127.0.0.1` on `media`.
Ports here describe the configured proxy targets; several services use module
defaults, so keep those defaults aligned with this table when changing inputs.

| Host under `home.local` | Backend                                             | Configuration                                                                                                                                                                                 |
| ----------------------- | --------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Base domain             | Homepage `:8082`                                    | [homepage.nix](homepage.nix)                                                                                                                                                                  |
| `chat`                  | Open WebUI `:8080`                                  | [open-webui.nix](open-webui.nix); Ollama on media is loopback-only and main only admits media to `:11434`                                                                                     |
| `media`                 | Jellyfin `:8096`                                    | [jellyfin/default.nix](jellyfin/default.nix)                                                                                                                                                  |
| `photos`                | Immich `:2283`                                      | [immich.nix](immich.nix)                                                                                                                                                                      |
| `archive`               | Kiwix `:9095`                                       | [kiwix.nix](kiwix.nix)                                                                                                                                                                        |
| `notes`, `dex`          | Outline `:3000`, Dex `:5556`                        | [outline.nix](outline.nix); OIDC login                                                                                                                                                        |
| `todo`                  | will-be-done `:3001`                                | [will-be-done/default.nix](will-be-done/default.nix); custom module/package; Outline owns `:3000`                                                                                             |
| `llm`                   | main `192.168.1.88:11434`                           | [nginx.nix](nginx.nix); basic auth; main admits media only                                                                                                                                    |
| `gist`                  | Opengist `:6157`                                    | [opengist/default.nix](opengist/default.nix)                                                                                                                                                  |
| `omdb`                  | OMDb lookup workerd backend (`:6000`)               | [omdb-lookup.nix](omdb-lookup.nix)                                                                                                                                                            |
| `design`                | Penpot frontend `127.0.0.1:9001`                    | [penpot.nix](penpot.nix); also loopback-only mailcatcher on `:1080`                                                                                                                           |
| `read`                  | Readest `:3030`, Kong `:8010`, RustFS `:9000`       | [readest.nix](readest.nix); self-hosted Supabase auth/rest, RustFS, and the web client                                                                                                        |
| `draw`                  | Static `pkgs.drawio`                                | `nginx.nix`; the declared `9040` port is unused                                                                                                                                               |
| `pdf`                   | BentoPDF-managed Nginx vhost                        | [bentopdf.nix](bentopdf.nix); separate from `nginx.nix`'s domain map                                                                                                                          |
| `alc`                   | alc-calc-managed Nginx vhost                        | [alc-calc.nix](alc-calc.nix); separate from `nginx.nix`'s domain map, like BentoPDF                                                                                                           |
| `box`, `car`, `money`   | Homebox `:7745`, LubeLogger `:5000`, Actual `:4000` | [homebox.nix](homebox.nix), [lubelogger.nix](lubelogger.nix), [actual.nix](actual.nix)                                                                                                        |
| `lift`                  | chisel `:8090`                                      | [chisel.nix](chisel.nix); loopback-only PocketBase app, served via chisel's upstream nginx vhost options; sensitive access; per-IP auth rate limiting is built in                             |
| `vault`                 | Vaultwarden `:8222`                                 | [vaultwarden.nix](vaultwarden.nix); Nginx vhost and PostgreSQL from the module                                                                                                                |
| `ntfy`                  | ntfy `:2586`                                        | [ntfy-sh.nix](ntfy-sh.nix)                                                                                                                                                                    |
| `sync`                  | Syncthing `127.0.0.1:8384`                          | [Shared Home Manager service](../../../../../../common/usr/mod/pkgs/srv/utils/syncthing.nix)                                                                                                  |
| `sync-main`             | main `192.168.1.88:8384`                            | main’s Syncthing GUI; main’s firewall admits media only                                                                                                                                       |
| `image`                 | `192.168.1.88:9090`                                 | main’s firewall admits media only; InvokeAI uses host networking                                                                                                                              |
| `unsloth`               | main `192.168.1.88:8888`                            | Unsloth Studio API on main; main’s firewall admits media only, studio's own API key is the remaining gate                                                                                     |
| `strata`                | main `192.168.1.88:8060`                            | Strata inference server on main ([user service](../../../../../../hosts/main/usr/mod/pkgs/srv/strata.nix)); stays idle until the one-time `strata launch` setup writes its profile; main’s firewall admits media only, the run config's API key is the remaining gate |
| `log`                   | OpenObserve `:5080`                                 | [openobserve/default.nix](openobserve/default.nix)                                                                                                                                            |
| `util`                  | `192.168.1.93:8080`                                 | mac’s socat forwarder admits media only; Nginx basic auth                                                                                                                                     |

Cross-host backends only accept media; media's nginx is the user-facing
ingress. Linux enforces this with source-address firewall rules; mac uses
`socat range=`.

`kiwix.nix` also starts a separate `kiwix-mcp` systemd service using streamable HTTP and `KIWIX_BASE_URL=http://localhost:9095`.

## Live TV guide

[epg.nix](epg.nix) regenerates an XMLTV guide for the iptv-org playlists on a
daily timer, following playlist changes by re-reading them each run. In Jellyfin,
run `systemctl start epg-guide` once, then add
`https://media.home.local/epg/guide.xml` as an XMLTV provider and enable it for
the tuners. Jellyfin's `Refresh Guide` task is configured to run daily at 11:05,
five minutes after `epg-guide` starts, so it picks up each new guide; channels
match by `tvg-id`. Unmatched channels (local affiliates, some Tubi-only) are
logged and skipped.

## Healthchecks

- `main` runs a systemd `healthcheck` timer every 5 minutes against
  `https://log.home.local/healthz`, posting to the public `ntfy.sh` instance on
  failure. It skips the first five minutes of 05:00 and 06:00 so OpenObserve's
  startup doesn't trip it.
- Additionally, an iOS healthcheck runs every 3 hours over Tailscale and posts
  to ntfy (through the public instance rather than the local one), covering
  the case where the entire lab is down.

## DNS, TLS, and runtime files

- [tailscale.nix](tailscale.nix) allows Tailscale alongside Mullvad using nftables split-tunnel marks.
- [unbound.nix](unbound.nix) resolves the `home.local` zone to `100.99.5.32` on the
  Tailscale interface, after `tailscaled-autoconnect.service`. Tailnet clients must
  use this resolver for the zone; client DNS setup is outside this directory.
- [Shared networking](../../../../../../common/sys/mod/cfg/hw/networking.nix)
  maps local hosts to `192.168.1.78` (loopback on media), opens HTTP/HTTPS on media
  and DNS on its Tailscale interface, and installs `home-local.pem` in Linux trust.
  Its comments describe manual macOS Keychain trust.
- [minica.nix](minica.nix) disables the NixOS ACME order services and timers while
  preserving the module's minica certificate implementation and the
  `security.acme.certs` interface used by Nginx. Its timer checks certificate
  expiry and restarts the upstream minica service when renewal is due. Dependent
  services reload after certificate generation, and the timer retries failed
  reloads; no ACME client starts. The checked-in `home-local.pem` must remain
  aligned with the persistent root in `/var/lib/acme/.minica` for client trust.
- Runtime secrets under `/run/secrets` are managed by the
  [sops-nix configuration](../../../../../../common/sec/README.md), including Tailscale,
  Dex/Outline, Homebox, Penpot, OpenObserve, Vaultwarden, backups, and shared host services.
  The Penpot file supplies container environment variables. Outline reuses Dex's client
  secret and currently disables Node TLS verification. Opengist generates its
  session secret in `/var/lib/opengist`, so it needs no entry unless OAuth or
  SMTP is configured.
- New sops files: `dex.yaml` (`password_env`), `chatbot-util.yaml`
  (`htpasswd`), `llm.yaml` (`htpasswd`, `basic`, `unsloth`, `strata`, Open
  WebUI `OLLAMA_API_CONFIGS`), and `will-be-done-alerts.yaml`
  (`environment`).
  Penpot DB credentials remain in `penpot.yaml`.
- Immich stores media at `/mnt/media/Pictures`. Kiwix reads
  `/mnt/media/Archives/library.xml`; add archives with `kiwix-manage library.xml add
file.zim` from that directory. Penpot persists assets and PostgreSQL data in
  `penpot_penpot_assets` and `penpot_penpot_postgres_v15` Podman volumes.
- Readest persists PostgreSQL in `readest_db-data`, the Supabase pgsodium key in
  `readest_db-config`, and book files in `readest_rustfs-data`. The
  `readest-migrations` oneshot applies `readest-src`'s base schema and numbered
  migrations on boot; run it again after bumping the `readest-src` input or the
  `ghcr.io/readest/readest` tag.
- Penpot's containers run images from digest pins in
  [container-images](../../../../../../common/drv/container-images/), loaded with `imageFile`, so
  podman never pulls at runtime. Bump them with `updatePkg container-images.<name> -u`, then
  rebuild `media`. Note that [penpot.nix](penpot.nix) is still marked as compose2nix output.

## Backups

- [backup.nix](backup.nix) defines the `backup.service` (root) oneshot and
  shared shell helpers, mirroring media, documents, and service
  exports/dumps to the offline USB drive. Ntfy reports success/failure;
  secrets live in `/run/secrets/backup`.
- Each service owns its commands in `homelab.backup.scripts.<name>`; jobs run in
  `homelab.backup.scriptPriority` order (lower first, then attribute name), each
  in its own subshell. Helpers include `rsync_mirror`, `sqlite_backup`,
  `pg_dump_local`, `pg_dump_container`, `podman_volume_backup`, `tar_gz_dir`,
  and `tar_zst_dir`. Host-wide documents/media/Cemu jobs are declared in
  [backup.nix](backup.nix) with priority 100 so service exports/dumps run first.
- Chisel's PocketBase SQLite needs a consistent copy, so its backup job stops
  the service, tars `/var/lib/chisel` to `Services/chisel.tar.gz`, and restarts
  it via an EXIT trap; restore by extracting that tarball over a fresh
  `/var/lib/chisel` owned `chisel:chisel` with mode `0750`.
- Hotplugging the drive fires a udev rule on its hardware `ID_SERIAL`
  (`backupSerial`) → `backup.service`. Fill that in from
  `udevadm info --query=property --name=/dev/sdX | grep '^ID_SERIAL'` on media
  with the drive plugged in, using the full `ID_SERIAL` rather than
  `ID_SERIAL_SHORT`. Matching the disk rather than a filesystem UUID keeps the
  trigger working across a reformat and needs no partition table, but it does
  depend on the drive reporting a serial — if that value is left as the
  placeholder, backups silently never run. The scripts don't assume the udisks2
  mountpoint: since udev fires before the automount lands, they poll ~30s and
  resolve the drive's mount by the same `ID_SERIAL`. So a surcharged
  `backup` volume landing at `backup-1` is still found. The drive is
  deliberately not declared to systemd, since udisks2 mounts it out-of-band and
  a `.mount` requirement would fail the job.
- On media, `/var/lib/backup/armed` is a local opt-in (`install -d -m 0755
/var/lib/backup && touch /var/lib/backup/armed`); leave it absent on a fresh
  media, or the `rsync --delete` mirrors wipe the drive from empty sources. Arm
  after restoring, `rm` before re-imaging.
- Mirror-only; snapshots are future work. Reformatting the drive keeps its
  serial, so the trigger stays live and the scripts re-seed the fresh volume.
- The `main` music rsync uses a passphrase-less root key at
  `/root/.ssh/backup-main` (never check it in), restricted on `main` to `from=`
  - `rrsync -ro`, so theft costs a music-dir read, not a shell. The client pulls
    `camdenboren@main:.` — not `:/` — with
    `-e "ssh -i /root/.ssh/backup-main -o BatchMode=yes"`.
