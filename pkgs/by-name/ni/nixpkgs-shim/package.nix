# `<nixpkgs>` shim for NIX_PATH, used by common/registry, solo/nixpkgs and pen.
#
# The `flake:` search path hook copies the whole nixpkgs tree into the store
# whenever it is missing there, and nix-direnv probes `<nixpkgs>` on every
# load. The shims import from `builtins.getFlake "nixpkgs"`, which is lazy
# (nix >= 2.35). A plain path keeps this content-addressed and build-free.
#
# - `lib`: third-party shell.nix files
# - `nixos`: nixos-option, nixos-install, nixos-container and bare nixos-rebuild
# - `nixos/lib`, `nixos/modules/module-list.nix`: nix-zsh-completions' _nixos-option

{ }:

"${./nixpkgs}"
