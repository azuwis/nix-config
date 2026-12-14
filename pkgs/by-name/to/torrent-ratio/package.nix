{
  fetchFromGitHub,
  buildGoModule,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "torrent-ratio";
  version = "0.11-unstable-2026-12-14";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "azuwis";
    repo = "torrent-ratio";
    rev = "783d251c9550cf76ef3abe8bf1f000bd3be0a34d";
    sha256 = "sha256-EytPXqk7KrTHjqM+inLosZnMZV9nAlvhszoNZX07o8Y=";
  };

  vendorHash = "sha256-bkb3l2s1BNPsYsr74QVVR3XDWMplMpkJ7Zrnp6Kccgk=";

  __darwinAllowLocalNetworking = true;

  passthru.updateScript = nix-update-script { extraArgs = [ "--version=branch" ]; };
})
