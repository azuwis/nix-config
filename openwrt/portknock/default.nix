{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.portknock;
in

{
  options.portknock = {
    enable = lib.mkEnableOption "portknock";
  };

  config = lib.mkIf cfg.enable {
    files.file = {
      "etc/firewall/portknock.sh".source = ./portknock.sh;
      "usr/libexec/firewall/portknock.uc".source = ./portknock.uc;
    };
    sops.uciKeys = [ ''^portknock\.'' ];
    uci.firewall.portknock = {
      ".type" = "include";
      path = "/etc/firewall/portknock.sh";
    };
  };
}
