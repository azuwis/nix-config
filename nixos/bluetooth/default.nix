{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.programs.bluetooth;
in
{
  options.programs.bluetooth = {
    enable = mkEnableOption "bluetooth";
    realtekFix = mkEnableOption "dropping Realtek Bluetooth firmware before shutdown";
  };

  config = mkIf cfg.enable {
    hardware.bluetooth.enable = true;

    # Realtek btusb chips (RTL8761B etc.) fail to reinitialize firmware
    # after warm reboot if runtime suspend kicks in.  Launchpad #1968604.
    boot.extraModprobeConfig = ''
      options btusb enable_autosuspend=n
    '';

    # Drop firmware on shutdown to work around RTL8761B/BU 0xfc61 timeout.
    # btrtl's drop_fw opcode is hci_opcode_pack(0x3f, 0x66):
    # https://github.com/torvalds/linux/commit/1996d9cad6ad
    systemd.services.realtek-bluetooth-drop-firmware = mkIf cfg.realtekFix {
      description = "Drop Realtek Bluetooth firmware before shutdown";
      wantedBy = [ "multi-user.target" ];
      after = [ "bluetooth.service" ];
      restartIfChanged = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        SyslogIdentifier = "realtek-bluetooth-drop-firmware";
        ExecStart = "${pkgs.coreutils}/bin/true";
        ExecStop = pkgs.writeShellScript "realtek-bluetooth-drop-firmware" ''
          for hci in /sys/class/bluetooth/hci*; do
            [ -e "$hci" ] || continue
            vendor=
            [ -r "$hci/device/../idVendor" ] && read -r vendor < "$hci/device/../idVendor"
            [ "$vendor" = "0bda" ] || continue
            dev=''${hci##*/}
            echo "Sending Realtek drop-firmware command to $dev"
            # Cap hcitool since the controller does not reply after dropping firmware.
            timeout 2 ${config.hardware.bluetooth.package}/bin/hcitool -i "$dev" cmd 0x3f 0x0066 || true
          done
          exit 0
        '';
      };
    };

    environment.systemPackages = [ pkgs.bluetuith ];
  };
}
