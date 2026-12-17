{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.chnroute;
in

{
  options.chnroute = {
    enable = lib.mkEnableOption "chnroute";
  };

  config = lib.mkIf cfg.enable {
    files.file."etc/chnroute.txt".source = pkgs.chnroutes2;

    uci.firewall.chnroute = {
      ".type" = "ipset";
      name = "chnroute";
      match = "dst_net";
      family = "ipv4";
      loadfile = "/etc/chnroute.txt";
    };
  };
}
