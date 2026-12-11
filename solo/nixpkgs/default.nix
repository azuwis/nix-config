{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:

{
  home.file.".config/nix/inputs".source = ../../inputs;

  environment.variables.NIX_PATH = "$HOME/.config/nix/inputs";
}
