{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (import ../../lib/my.nix) getModules;
  inherit (lib) mkDefault mkEnableOption mkIf;
  cfg = config.services.hass;
in

# https://www.home-assistant.io/integrations/http/
# HTTP server settings are configured in the UI, YAML is ignored since Home Assistant 2026.8
# Fresh deployment: set these under Settings > System > Network > HTTP server
#   Listen addresses = 127.0.0.1
#   Trust X-Forwarded-For = on
#   Trusted proxies = 127.0.0.1/32
# The nginx reverse proxy below depends on these values.
{
  imports = getModules [ ./. ];

  options.services.hass = {
    enable = mkEnableOption "hass";

    automations = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Home Assistant automations YAML content";
    };
  };

  config = mkIf cfg.enable {
    services.hass = {
      # aligenie = true;
      braviatv = true;
      # gree = true;
      gree2 = true;
      mini-media-player = true;
      mobile_app = true;
      # python_script = true;
      simple-thermostat = true;
      smartir = true;
      ubus = true;
      # weather = true;
      xiaomi_gateway3 = true;
      xiaomi_miot = true;
      # zhibot = true;
      # zigbee2mqtt = true;
      # zigbee2mqtt-networkmap = true;
    };

    environment.etc."home-assistant/automations.yaml".text = cfg.automations;

    # let my.user read data dir
    users.users.hass.homeMode = "0750";
    systemd.services.home-assistant.serviceConfig.UMask = lib.mkForce "0027";
    systemd.tmpfiles.rules = [
      "a+ ${config.services.home-assistant.configDir} - - - - d:u:${config.my.user}:r-x,u:${config.my.user}:r-x"
    ];

    services.home-assistant = {
      enable = true;
      # Override default value [ "default_config" "met" "esphome" ], may cause problems for onboarding
      extraComponents = [
        "default_config"
        "isal" # speedup zlib compression, websocket connections https://www.home-assistant.io/integrations/isal
      ];
      extraPackages = ps: with ps; [ holidays ];
    };

    age.secrets.hass = {
      file = "${inputs.my.outPath}/hass.age";
      path = "${config.services.home-assistant.configDir}/secrets.yaml";
      owner = "hass";
      group = "hass";
    };

    services.home-assistant.config = {
      homeassistant = {
        name = "Home";
        country = "CN";
        latitude = "!secret latitude";
        longitude = "!secret longitude";
        elevation = "!secret elevation";
        # Keep icon unchanged across on/off states (color still reflects state)
        customize_domain.climate.icon = "mdi:air-conditioner";
        customize_domain.fan.icon = "mdi:fan";
        customize_domain.humidifier.icon = "mdi:air-humidifier";
        customize_domain.light.icon = "mdi:lightbulb";
        customize_domain.switch.icon = "mdi:toggle-switch-variant";
        packages = "!include_dir_named packages";
      };
      frontend = { };
      config = { };
      history = { };
      logbook = { };
      sun = { };
      logger.default = "warning";
      automation = "!include /etc/home-assistant/automations.yaml";
    };

    services.nginx.enhance = mkDefault true;
    services.nginx.virtualHosts.hass = {
      serverName = "h.${config.my.domain}";
      onlySSL = true;
      useACMEHost = "default";
      extraConfig = ''
        ssl_client_certificate ${config.my.ca};
        ssl_verify_client on;
      '';
      locations."/" = {
        proxyPass = "http://127.0.0.1:8123";
        proxyWebsockets = true;
      };
    };
  };
}
