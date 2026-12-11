{
  config,
  lib,
  pkgs,
  ...
}:

{
  # nix.gc = {
  #   automatic = true;
  #   options = "--delete-older-than 30d";
  # };
  nix.optimise.automatic = lib.mkDefault true;
  nix.settings = {
    # https://docs.lix.systems/manual/lix/stable/release-notes/rl-2.91.html
    # Reject options set by flakes by default
    accept-flake-config = false;
    extra-experimental-features = [
      "flakes"
      "nix-command"
    ];
    flake-registry = "";
    # Use multiple TCP connections to substituters, increase download speed
    # https://discourse.nixos.org/t/77064
    http2 = false;
    # This keeps build time paths like compilers and source tarballs, may require
    # 20G+ after keeping multiple direnv profiles
    # keep-outputs = true;
    log-lines = 25;
    tarball-ttl = 43200;
  };
  # A rev-pinned fetch left the cached repo with no ref to negotiate from, so
  # git re-downloaded the whole snapshot. 2.36.0 fetches the rev into a
  # negotiation ref, so later fetches only download the delta.
  # https://github.com/NixOS/nix/commit/74d9f993be1ca84e056984a092eb2836b321645c
  nix.package = pkgs.nixVersions.latest;
  time.timeZone = "Asia/Shanghai";
}
