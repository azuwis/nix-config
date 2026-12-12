{
  fetchFromGitHub,
  buildGoModule,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "torrent-ratio";
  version = "0.11-unstable-2026-12-09";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "azuwis";
    repo = "torrent-ratio";
    rev = "893fe9284451e1a8b856344ed0586d5ddc5136c4";
    sha256 = "sha256-BrCXWUADFHdwTF08qZes1z5yz4K36czBf7F5vmOiEJ8=";
  };

  vendorHash = "sha256-mJq1qNe9KxMcJYpynCb+RAVJZgkp5y3eSG8r20I0sNw=";

  __darwinAllowLocalNetworking = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
})
