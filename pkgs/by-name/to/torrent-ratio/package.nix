{
  fetchFromGitHub,
  buildGoModule,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "torrent-ratio";
  version = "0.11-unstable-2026-12-07";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "azuwis";
    repo = "torrent-ratio";
    rev = "7824dad3dfd4141658d647fe74bcb7ccbb9ebd57";
    sha256 = "sha256-mR2hVM+N6YCsZ5sSQ88ZN80f1Cu+y8pAbHYM30c0PDY=";
  };

  vendorHash = "sha256-mJq1qNe9KxMcJYpynCb+RAVJZgkp5y3eSG8r20I0sNw=";

  __darwinAllowLocalNetworking = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
})
