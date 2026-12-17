{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.wanlimit;
in

{
  options.wanlimit = {
    enable = lib.mkEnableOption "wanlimit";
  };

  config = lib.mkIf cfg.enable {
    files.file = {
      "etc/firewall/wanlimit.sh".source = ./wanlimit.sh;
      "usr/libexec/firewall/wanlimit.uc".source = ./wanlimit.uc;
    };
    sops.uciKeys = [ ''^wanlimit\.'' ];
    uci.firewall.wanlimit = {
      ".type" = "include";
      path = "/etc/firewall/wanlimit.sh";
    };
  };
}
