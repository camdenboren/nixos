{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_11,
  nodejs,
  bun,
  makeWrapper,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "will-be-done";
  version = "0.16.0";

  src = fetchFromGitHub {
    owner = "will-be-done";
    repo = "will-be-done";
    tag = "v${finalAttrs.version}";
    hash = "sha256-UWSIez1BRE4/uU1IkBXXrkJTVXj7N1rXaFljhdkl1tg=";
  };

  __structuredAttrs = true;
  strictDeps = true;

  # Dependency closure needed for the web frontend and the API server,
  # matching the upstream Dockerfile's filtered install.
  pnpmWorkspaces = [
    "@will-be-done/web..."
    "@will-be-done/api..."
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      pnpmWorkspaces
      ;
    pnpm = pnpm_11;
    fetcherVersion = 5;
    hash = "sha256-e/1RWjT95Wby0UAeT6KIsBSpxhZ+gaqJEM0QG6Mug/Q=";
  };

  nativeBuildInputs = [
    pnpm_11
    pnpmConfigHook
    nodejs
    makeWrapper
  ];

  # bun is only needed on PATH for the test suite (`bun test`); the runtime
  # wrapper references it by absolute path via lib.getExe, and with
  # strictDeps = true buildInputs would not be on PATH anyway.
  nativeCheckInputs = [ bun ];

  buildPhase = ''
    runHook preBuild

    # Frontend: plain `vite build`, as in the upstream Dockerfile
    # (the `tsgo -b` typecheck step is skipped, like upstream).
    pushd apps/web
    pnpm exec vite build
    popd

    # Backend: flat, symlink-free production node_modules, mirroring the
    # upstream Dockerfile so the Bun runtime never has to chase symlinks.
    pnpm --filter @will-be-done/api deploy --prod \
      --config.inject-workspace-packages=true --config.node-linker=hoisted \
      "$TMPDIR/api"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dd "$out/lib/will-be-done"
    cp -a --no-preserve=mode,ownership "$TMPDIR/api" "$out/lib/will-be-done/api"

    # The API serves the built frontend from <package>/public
    # (see publicRoot in apps/api/src/server.ts).
    cp -a apps/web/dist "$out/lib/will-be-done/api/public"

    install -Dm 444 LICENSE.md "$out/share/doc/will-be-done/LICENSE.md"

    install -Dd "$out/bin"
    makeWrapper "${lib.getExe bun}" "$out/bin/will-be-done" \
      --add-flags "--preload" \
      --add-flags "$out/lib/will-be-done/api/src/instrument.ts" \
      --add-flags "$out/lib/will-be-done/api/src/start.ts"

    runHook postInstall
  '';

  doCheck = true;

  # Unit tests use Bun's built-in runner (bun test), excluding e2e specs.
  # They mock external services, bind ephemeral loopback ports, and keep
  # all state under TMPDIR, so they are sandbox-safe.
  checkPhase = ''
    runHook preCheck

    pnpm --filter @will-be-done/api test

    runHook postCheck
  '';

  meta = {
    description = "Local-first task manager with a visual weekly timeline. Works offline, syncs across devices, and self-hosts with one Docker command. Uses SQLite by default, so no external database is needed";
    homepage = "https://github.com/will-be-done/will-be-done";
    changelog = "https://github.com/will-be-done/will-be-done/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.agpl3Only;
    mainProgram = "will-be-done";
    platforms = lib.platforms.all;
  };
})
