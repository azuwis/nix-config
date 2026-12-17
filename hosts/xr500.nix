{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ ../openwrt ];

  builder.hostname = "xr500";
  builder.profile = "netgear_xr500";

  chnroute.enable = true;
  ddns.enable = true;
  etherwake.enable = true;
  hass.enable = true;
  portknock.enable = true;

  wireguard.enable = true;
  uci.firewall."@zone[name=lan]"."network+" = [ "wg1" ];
  uci.firewall."@zone[name=wan]"."network+" = [ "wg0" ];

  builder.packages = [
    "dnsmasq-full" # Need nftset for policy-based routing
  ];

  files.file."etc/crontabs/root".text = "0 3 */3 * * /usr/bin/killall -HUP pppd";

  # https://openwrt.org/toh/netgear/r7800#performance_tuning
  uci.network.globals.packet_steering = "2";
  uci.network.globals.steering_flows = "128";
}
