{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.services.hass;
in

# OpenWrt (ubus) settings are configured in the UI
# https://www.home-assistant.io/integrations/ubus/
# Fresh deployment: add OpenWrt (ubus) under Settings > Devices & services > Add Integration
#   Host = xr500.lan
#   Username = hass
#   DHCP software = none
# Device tracker entities are disabled by default, enable them under the integration
# Find the az, tf and epson_projector clients, then rename each to device_tracker.<name>
{
  options.services.hass = {
    ubus = mkEnableOption "ubus";
  };

  config = mkIf (cfg.enable && cfg.ubus) {
    services.home-assistant.extraComponents = [ "ubus" ];

    services.hass.automations = ''
      - alias: Scene primary bedroom movie on
        triggers:
          - trigger: state
            entity_id: device_tracker.epson_projector
            from: "not_home"
            to: "home"
        actions:
          - action: scene.create
            data:
              scene_id: primary_bedroom_before
              snapshot_entities:
                - cover.lumi_hmcn01_7c8c_motor_control
                - light.primary_bedroom
          - if:
              - condition: sun
                after: sunrise
                before: sunset
            then:
              - action: cover.set_cover_position
                target:
                  entity_id: cover.lumi_hmcn01_7c8c_motor_control
                data:
                  position: 20
          - if:
              - condition: state
                entity_id: light.primary_bedroom
                state: "on"
            then:
              - action: light.turn_on
                target:
                  entity_id: light.primary_bedroom
                data:
                  brightness: 3
          - action: media_player.turn_on
            target:
              entity_id: media_player.edifier_r2000db
          - delay: 2
          - action: media_player.select_source
            target:
              entity_id: media_player.edifier_r2000db
            data:
              source: Bluetooth

      - alias: Scene primary bedroom movie off
        triggers:
          - trigger: state
            entity_id: device_tracker.epson_projector
            from: "home"
            to: "not_home"
        actions:
          - action: media_player.turn_off
            target:
              entity_id: media_player.edifier_r2000db
          - if:
              - condition: sun
                after: sunrise
                before: sunset
            then:
              - action: scene.turn_on
                target:
                  entity_id: scene.primary_bedroom_before
    '';
  };
}
