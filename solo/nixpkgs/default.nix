{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:

{
  environment.variables.NIX_PATH = "nixpkgs=${pkgs.nixpkgs-shim}";
}
