{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.rift;
in

{
  options.services.rift = {
    enable = lib.mkEnableOption "rift window manager";
    package = lib.mkPackageOption pkgs "rift-wm" { };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    launchd.user.agents.rift = {
      environment = {
        NIX_SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
      };
      serviceConfig = {
        ProgramArguments = [
          "${lib.getExe cfg.package}"
          "--config"
          "${./config.toml}"
        ];
        RunAtLoad = true;
        KeepAlive.SuccessfulExit = false;
        KeepAlive.Crashed = true;
        ProcessType = "Interactive";
        LimitLoadToSessionType = "Aqua";
        Nice = -20;
        WorkingDirectory = config.users.users.${config.my.user}.home;
      };
      path = [
        cfg.package
        config.environment.systemPath
      ];
      managedBy = "services.rift.enable";
    };
  };
}
