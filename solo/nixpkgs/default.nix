{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:

{
  environment.variables.NIX_PATH = "nixpkgs=flake:nixpkgs";
}
