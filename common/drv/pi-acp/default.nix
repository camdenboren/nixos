{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage (finalAttrs: {
  pname = "pi-acp";
  version = "0.0.36";
  src = fetchFromGitHub {
    owner = "svkozak";
    repo = "pi-acp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-a/96CITPWY0EablzibxhbD3H4QYusWFBbo1nSz0YZKs=";
  };

  npmDepsHash = "sha256-15pACGGJYxTnlfsfsWmKh7gNx5wHyNSWYNXRIfruthw=";

  meta = {
    description = "ACP adapter for pi coding agent";
    homepage = "https://github.com/svkozak/pi-acp";
    changelog = "https://github.com/svkozak/pi-acp/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    mainProgram = "pi-acp";
    platforms = lib.platforms.all;
  };
})
