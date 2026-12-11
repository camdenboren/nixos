# Derivations

Each `<package>/default.nix` is a function returning a package. The modules in
[../ovy](../ovy/README.md) expose these through `pkgs` using `callPackage`;
installing a package still requires a host package list or service reference.

## Package layout

| Area          | Implementation                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Linux audio   | `audiogridder` installs into `lib/vst`, `loudmax` into `lib/ladspa`, and `neural-amp-modeler-lv2` builds with CMake into `lib/lv2`. `sitala` unpacks a Debian package and patches ELF dependencies.                                                                                                                                                                                                                                                                                                                                                                                                                |
| Windows audio | Most remaining audio packages extract binaries into `lib/winvst3` for Wine/yabridge. This directory also holds Abstract Vox's DLL and instrument data.                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| Melda         | `maudioplugins` reads component versions/hashes from `sources.json`; `extract.py` extracts selected free plugins and shared ProgramData.                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| Wine graphics | `dxvk-bin` preserves the upstream `x32`/`x64` DLL layout.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| Homelab       | `drawio`, `actual-cli`, and `outline-export` build web assets with JDK, Yarn Berry, and Go respectively. `omdb-lookup` serves an OMDb widget; `will-be-done` packages a Bun-based task manager (Vite frontend plus Fastify API) from a pnpm workspace, served by the homelab's `will-be-done` NixOS module; `workerd` provides the Cloudflare Workers runtime. `container-images` pins the Penpot and InvokeAI container images by digest in `sources.json` (refresh with `updatePkg container-images.<name> -u`). `readest` overrides nixpkgs' desktop build to load `/runtime-config.js` from `read.home.local`. |
| EPG           | `epg` compiles iptv-org's TypeScript CLI to JavaScript with `tsc`; its npm dependencies are reclassified and pruned because the upstream package lists build/test/lint tooling as runtime dependencies, and jest's `sites/*/__data__` fixtures are dropped. `epg-refresh` builds an XMLTV `channels.xml` from the `tvg-id`s of the Jellyfin playlists and runs the CLI.                                                                                                                                                                                                                                            |
| Agents        | `pi-acp`, `pi-lsp`, and `pi-mcp-adapter` provide AI agent tooling via `buildNpmPackage` or native binaries; `pi-permission-system` uses `pnpm`; `kiwix-mcp` uses `buildPythonApplication`; `pi-sandbox` uses `pnpm` with `nodejs`.                                                                                                                                                                                                                                                                                                                                                                                 |
| Browser       | `vimium-new-tab-page` requires `buildFirefoxXpiAddon`, supplied by the Firefox overlay.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |

Windows plugins are connected to the Wine prefix by the `install-plugins`
user service in [install-plugins.nix](../../hosts/main/usr/mod/pkgs/srv/install-plugins.nix),
including Melda's ProgramData and DXVK. Extracting a package alone does not
perform that setup. Binary archives have platform constraints even where
package metadata is permissive.

## Build and update

From the repository root, build through a host's overlaid, flake-pinned package set:

```sh
nix build .#nixosConfigurations.main.pkgs.nova
```

Use an appropriate builder for the host platform. The `bld` shell alias also builds
`default.nix` in the current directory, but uses `<nixpkgs>` instead of the flake's
package set and does not supply overlay-specific arguments.

For custom package updates, use the `updatePkg` Bash function from
[bash.nix](../usr/mod/pkgs/bin/coding/bash.nix), also from the repository root:

```sh
updatePkg nova
# On main, equivalent to:
nix-update nixosConfigurations.main.pkgs.nova --flake
```

Pass the package's overlay attribute name. The function targets the package set
of the host that generated your shell (`hostname` in
[bash.nix](../usr/mod/pkgs/bin/coding/bash.nix)). Review the
resulting diff and build the package afterward.

- Update `version`, the source URL/revision, and the matching source hash together.
  npm packages also carry `npmDepsHash`; `pi-mcp-adapter` repairs its lockfile before
  dependency fetching and reuses that repaired lockfile during the build. Yarn Berry
  packages instead carry an `offlineCache` hash plus `missing-hashes.json`, both
  refreshed by the package's updater.
- Packages with `passthru.updateScript` use either a local `update.sh` or shared
  `updateScriptAO.sh` / `updateScriptTDR.sh` with arguments declared in the derivation.
  Run these from within the checkout, or through `nix-update` with `-u` so the script
  handles version, hashes, and generated files together. For example:

  ```sh
  ./common/drv/updateScriptTDR.sh tdr-nova Nova nova/default.nix
  ./common/drv/maudioplugins/update.sh
  ```

- Review updater changes and build the affected package. Melda's updater modifies
  `sources.json`; its package version comes from the generic Windows kernel entry.

To add a package, create its derivation, expose it in the relevant overlay, then
reference `pkgs.<name>` in the consuming module. Keep extraction paths aligned with
the consumer, especially `lib/winvst3` and Melda's shared data path.
