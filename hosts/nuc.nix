{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ../nixos
    ./hardware-nuc.nix
  ];

  # On nuc, DualSense controller only worked on first pair on kernel 6.12, fixed in >= 6.17.
  # 26.05 defaults to 6.18, workaround no longer needed.
  # Bluetooth adapter: 0bda:a725 Realtek Semiconductor Corp. Bluetooth Radio
  # boot.kernelPackages = pkgs.linuxPackages_latest;

  # The NUC does not power-cycle the RTL8761B/BU dongle on warm reboot.
  programs.bluetooth.realtekFix = true;

  powerManagement.cpuFreqGovernor = "schedutil";
  fileSystems."/".options = [ "compress-force=zstd" ];
  fileSystems."/srv".options = [ "compress=zstd" ];
  networking.hostName = "nuc";
  # networking.useDHCP = false;
  # networking.vlans.vlan1.id = 1;
  # networking.vlans.vlan1.interface = "eno1";
  # networking.interfaces.vlan1.useDHCP = true;
  # networking.vlans.vlan5.id = 5;
  # networking.vlans.vlan5.interface = "eno1";
  # networking.interfaces.vlan5.ipv4 = {
  #   addresses = [{ address = "192.168.20.250"; prefixLength = 24; }];
  #   routes = [{ address = "240.0.0.0"; prefixLength = 4; }];
  # };
  # services.beesd.filesystems = {
  #   nixos = {
  #     spec = "/";
  #     hashTableSizeMB = 128;
  #     verbosity = "info";
  #     extraOptions = [
  #       "--loadavg-target"
  #       "2.0"
  #     ];
  #   };
  # };

  # services.evdevhook.enable = true;
  desktop.enable = true;
  programs.dualsensectl.enable = true;
  services.hass.enable = true;
  hardware.intelGpu.enable = true;
  services.nix-builder.client.enable = true;
  # services.photoprism.enhance = true;
  programs.retroarch.enable = true;
  services.torrent.enable = true;
  # programs.uxplay.enable = true;
  programs.wayland.startup.initlock = lib.mkForce [ ];
  services.evsieve.enable = true;
  services.evsieve.dualsense = true;
  services.mskb.enable = true;
  services.scinet.enable = true;
  zramSwap.enable = true;

  programs.swayidle.enable = false;

  programs.niri.extraConfig = ''
    output "HDMI-A-1" {
      mode "1920x1080@60.000"
    }
  '';

  programs.sway.extraConfig = ''
    bindsym XF86HomePage exec ~/bin/xf86homepage
    bindsym XF86Tools exec ~/bin/xf86tools
    # workaround for yambar sway module not getting updates
    exec swaymsg -t subscribe '["output"]' && sleep 5 && pkill yambar
  '';

  environment.systemPackages = with pkgs; [ moonlight-qt ];

  services.nginx.virtualHosts.d = {
    serverName = "d.${config.my.domain}";
    onlySSL = true;
    useACMEHost = "default";
    extraConfig = ''
      ssl_client_certificate ${config.my.ca};
      ssl_verify_client on;
    '';
    locations."/" = {
      proxyPass = "http://${config.my.builder}:8082";
      proxyWebsockets = true;
      recommendedProxySettings = false;
      extraConfig = ''
        # Any proxy_set_header here replaces the headers from the http-level
        # recommendedProxySettings. Repeat them so the client address and
        # request scheme still reach the service.
        proxy_set_header Host 127.0.0.1;
        proxy_set_header Origin "http://127.0.0.1";
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-Server $hostname;
      '';
    };
  };
}
