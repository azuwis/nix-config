{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ ../darwin ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  networking.hostName = "mbp";
  desktop.enable = true;

  environment.systemPackages = with pkgs; [
    moonlight-qt
  ];

  # For `apps/darwin-vm-pn532.nix`
  # nix.linux-builder.enable = true;

  # For `vm/`
  nix.linux-builder.enhance = true;
}
