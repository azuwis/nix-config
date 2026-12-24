{
  config,
  lib,
  pkgs,
  ...
}:

{
  environment.systemPackages = [ pkgs.wrapped-dsh ];

  systemd.services.dsh = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = lib.getExe pkgs.wrapped-dsh;
      Restart = "on-failure";
      User = config.vm.user;
      WorkingDirectory = config.vm.home;
    };
  };

  virtualisation.sharedDirectories.dsh = {
    source = ''"$HOME"/.dsh'';
    target = "${config.vm.home}/.dsh";
  };
  vm.forwardPorts = [
    {
      guest.port = 3080;
      host.port = 3080;
    }
  ];
  vm.ssh.hostPort = 31025;
}
