{
  fetchFromGitHub,
  buildGoModule,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "torrent-ratio";
  version = "0.11-unstable-2026-12-26";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "azuwis";
    repo = "torrent-ratio";
    rev = "da6a808f63598696cffc1a6e3727f9a0b694d0c5";
    sha256 = "sha256-tn+gRGnilZdNnQYpTYWcrYWAjxPtjTsjxheSqfN/Ncc=";
  };

  vendorHash = "sha256-eblU93LnkuCn3dLE9PgjOPivg6CSjrfVX2tZ1gMv5y8=";

  __darwinAllowLocalNetworking = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
})
